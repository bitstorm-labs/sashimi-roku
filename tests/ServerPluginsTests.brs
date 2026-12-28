' Off-device tests for source/utils/ServerPlugins.bs (Settings > Server
' Plugins, #269): Jellyfin status mapping, GUID matching, the skip-segment
' roll-up, the probes and the "5 of 5 found" summary. The vectors are
' Apple's SashimiTests/ServerPluginsTests.swift.

sub main()
    t = { passed: 0, failed: 0 }

    testStatusDecoding(t)
    testLabelsAndTones(t)
    testListsPurpose(t)
    testProblemStatusSaysWhatBreaks(t)
    testLiveServer(t)
    testGuidForms(t)
    testNameIsOnlyFallback(t)
    testSupersededCopy(t)
    testSkipSegments(t)
    testSummary(t)
    testNonAdmin(t)
    testProbeAndAdminOutcome(t)
    testSubtitleStates(t)
    testServerNameAndVersionColumn(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else if (type(actual) = "String" or type(actual) = "roString") and (type(expected) = "String" or type(expected) = "roString") and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

function plugin(name as string, version as string, status as dynamic, id as dynamic) as object
    return { Name: name, Version: version, Status: status, Id: id }
end function

function rowFor(rows as object, id as string) as object
    for each r in rows
        if r.id = id then return r
    end for
    return invalid
end function

function badgeKinds(rows as object) as string
    out = []
    for each r in rows
        k = r.badge.kind
        if k = "status" then k = "status:" + r.badge.status
        if k = "providers" then k = "providers:" + r.badge.count.ToStr()
        out.push(k)
    end for
    return out.Join(",")
end function

function dot() as string
    return " " + Chr(183) + " "
end function

sub testStatusDecoding(t as object)
    json = ParseJson("[{""Status"":""Active""},{""Status"":""Restart""},{""Status"":""Deleted""},{""Status"":""Disabled""},{""Status"":""NotSupported""},{""Status"":""Malfunctioned""},{""Status"":""Superceded""},{""Status"":5},{""Status"":""Sideways""}]")
    got = []
    for each p in json
        got.push(ServerPlugins_statusOf(p.Status))
    end for
    eq(t, "every Jellyfin status", got.Join(","), "active,restart,deleted,disabled,notSupported,malfunctioned,superseded,malfunctioned,unknown:Sideways")
    eq(t, "missing status", ServerPlugins_statusOf(invalid), "unknown:")
    eq(t, "missing status label", ServerPlugins_badgeLabel({ kind: "status", status: "unknown:" }), "Unknown")
    eq(t, "unknown status keeps its text", ServerPlugins_badgeLabel({ kind: "status", status: "unknown:Sideways" }), "Sideways")
end sub

sub testLabelsAndTones(t as object)
    expected = [
        ["active", "Active", "ok"]
        ["restart", "Restart needed", "warning"]
        ["deleted", "Removed on restart", "warning"]
        ["disabled", "Disabled", "warning"]
        ["notSupported", "Not supported", "failure"]
        ["malfunctioned", "Failed to load", "failure"]
        ["superseded", "Superseded", "neutral"]
    ]
    for each e in expected
        b = { kind: "status", status: e[0] }
        eq(t, e[0] + " label", ServerPlugins_badgeLabel(b), e[1])
        eq(t, e[0] + " tone", ServerPlugins_badgeTone(b), e[2])
    end for
    eq(t, "not installed", ServerPlugins_badgeLabel({ kind: "notInstalled" }), "Not installed")
    eq(t, "detected", ServerPlugins_badgeLabel({ kind: "detected" }), "Detected")
    eq(t, "not detected", ServerPlugins_badgeLabel({ kind: "notDetected" }), "Not detected")
    eq(t, "admin only", ServerPlugins_badgeLabel({ kind: "adminOnly" }), "Only an admin can check this")
    eq(t, "detected is ok", ServerPlugins_badgeTone({ kind: "detected" }), "ok")
    eq(t, "admin only is neutral", ServerPlugins_badgeTone({ kind: "adminOnly" }), "neutral")
    ' The mockup's glyphs: filled dot, triangle, cross, ring, dash.
    eq(t, "active glyph", ServerPlugins_badgeGlyph({ kind: "status", status: "active" }), Chr(9679))
    eq(t, "restart glyph", ServerPlugins_badgeGlyph({ kind: "status", status: "restart" }), Chr(9650))
    eq(t, "failed glyph", ServerPlugins_badgeGlyph({ kind: "status", status: "malfunctioned" }), Chr(10005))
    eq(t, "missing glyph", ServerPlugins_badgeGlyph({ kind: "notInstalled" }), Chr(9675))
    eq(t, "admin-only glyph", ServerPlugins_badgeGlyph({ kind: "adminOnly" }), Chr(8211))
    ' SceneGraph colours are #RRGGBBAA: alpha last.
    eq(t, "tone colour alpha last", Right(ServerPlugins_toneColor("ok"), 2), "FF")
end sub

sub testListsPurpose(t as object)
    eq(t, "lists purpose", ServerPlugins_catalogEntry("lists").purpose, "Shared lists, list owners, the Watchlist and Wrapped")
end sub

sub testProblemStatusSaysWhatBreaks(t as object)
    rows = ServerPlugins_adminRows([plugin("Channels", "0.11.0", "Restart", "7a3f1c925d644b089f216c8e5b0a4d73")])
    ch = rowFor(rows, "channels")
    eq(t, "restart badge", ch.badge.status, "restart")
    eq(t, "restart version", ch.version, "0.11.0")
    eq(t, "restart detail", ch.detail, "SashimiTV channels won't appear until Jellyfin restarts")
    lists = rowFor(rows, "lists")
    eq(t, "missing badge", lists.badge.kind, "notInstalled")
    eq(t, "missing detail", lists.detail, "Shared lists won't show who owns them, and there's no Watchlist or Wrapped until this is installed")
    eq(t, "missing version", lists.version, "")
    eq(t, "missing version column", ServerPlugins_versionText(lists), Chr(8212))
    ' Every other status's sentence.
    p = ServerPlugins_catalogEntry("themeSongs")
    eq(t, "malfunctioned detail", ServerPlugins_rowDetail(p, { kind: "status", status: "malfunctioned" }), "Show and movie pages stay silent: Jellyfin couldn't load it")
    eq(t, "not supported detail", ServerPlugins_rowDetail(p, { kind: "status", status: "notSupported" }), "Show and movie pages stay silent: it doesn't support this Jellyfin version")
    eq(t, "disabled detail", ServerPlugins_rowDetail(p, { kind: "status", status: "disabled" }), "Show and movie pages stay silent while it's disabled")
    eq(t, "deleted detail", ServerPlugins_rowDetail(p, { kind: "status", status: "deleted" }), "Show and movie pages stay silent after the next restart")
    eq(t, "superseded keeps the purpose", ServerPlugins_rowDetail(p, { kind: "status", status: "superseded" }), "Theme music on show and movie pages")
end sub

' Shape copied from a live server's GET /Plugins: four-part versions,
' dashless GUIDs, other plugins mixed in.
sub testLiveServer(t as object)
    json = ParseJson("[{""Name"":""AniDB"",""Version"":""13.0.0.0"",""Status"":""Active"",""Id"":""a2b2a7edaa284521a64a63d86901f246""},{""Name"":""Channels"",""Version"":""0.11.0.0"",""Status"":""Active"",""Id"":""7a3f1c925d644b089f216c8e5b0a4d73""},{""Name"":""Continue Watching"",""Version"":""0.2.0.0"",""Status"":""Active"",""Id"":""a286cbd2ce2246adad0fd49491cce52a""},{""Name"":""Intro Skipper"",""Version"":""12.0.6.0"",""Status"":""Active"",""Id"":""c83d86bba1e04c35a113e2101cf4ee6b""},{""Name"":""Sashimi Lists"",""Version"":""0.1.0.0"",""Status"":""Active"",""Id"":""d95b448462cb487392c566a65b86b420""},{""Name"":""Segment Editor"",""Version"":""12.0.20.0"",""Status"":""Active"",""Id"":""ace21d44a4e54a85ae75acd2e24a9574""},{""Name"":""TheIntroDB"",""Version"":""1.3.0.0"",""Status"":""Active"",""Id"":""c9e41b9563e445e29db6b83df21ae5e7""},{""Name"":""Theme Songs"",""Version"":""1.0.4.0"",""Status"":""Active"",""Id"":""d8d1d1a14d9e4d559a2e0a0a1f5b7c31""}]")
    rows = ServerPlugins_adminRows(json)
    versions = []
    for each r in rows
        versions.push(r.version)
    end for
    eq(t, "live versions", versions.Join("|"), "0.1.0|0.11.0|0.2.0|1.0.4|")
    eq(t, "live badges", badgeKinds(rows), "status:active,status:active,status:active,status:active,providers:3")
    eq(t, "live provider line", rows[4].providerLine, "Intro Skipper 12.0.6" + dot() + "TheIntroDB 1.3.0" + dot() + "Segment Editor 12.0.20")
    eq(t, "row order", rows[0].title + "," + rows[1].title + "," + rows[2].title + "," + rows[3].title + "," + rows[4].title, "Sashimi Lists,Channels,Continue Watching,Theme Songs,Skip segments")
    eq(t, "a real revision is kept", ServerPlugins_displayVersion("1.2.3.4"), "1.2.3.4")
    eq(t, "three-part as is", ServerPlugins_displayVersion("1.0.4"), "1.0.4")
    eq(t, "no version", ServerPlugins_displayVersion(invalid), "")
end sub

sub testGuidForms(t as object)
    forms = [
        "7a3f1c925d644b089f216c8e5b0a4d73"
        "7a3f1c92-5d64-4b08-9f21-6c8e5b0a4d73"
        "7A3F1C92-5D64-4B08-9F21-6C8E5B0A4D73"
        "{7a3f1c92-5d64-4b08-9f21-6c8e5b0a4d73}"
    ]
    for each form in forms
        rows = ServerPlugins_adminRows([plugin("Renamed by someone", "0.11.0", "Active", form)])
        eq(t, "guid form " + form, badgeKinds([rowFor(rows, "channels")]), "status:active")
    end for
end sub

sub testNameIsOnlyFallback(t as object)
    byName = ServerPlugins_adminRows([plugin("Theme Songs", "1.0.4", "Active", "00000000000000000000000000000000")])
    eq(t, "matched by name", rowFor(byName, "themeSongs").version, "1.0.4")
    ' A plugin carrying Theme Songs' GUID wins over one merely named so.
    both = ServerPlugins_adminRows([
        plugin("Theme Songs", "9.9.9", "Active", "ffffffffffffffffffffffffffffffff")
        plugin("Something", "1.0.4", "Restart", "d8d1d1a1-4d9e-4d55-9a2e-0a0a1f5b7c31")
    ])
    eq(t, "guid beats name badge", rowFor(both, "themeSongs").badge.status, "restart")
    eq(t, "guid beats name version", rowFor(both, "themeSongs").version, "1.0.4")
    eq(t, "nothing installed", badgeKinds(ServerPlugins_adminRows(invalid)), "notInstalled,notInstalled,notInstalled,notInstalled,notInstalled")
end sub

sub testSupersededCopy(t as object)
    rows = ServerPlugins_adminRows([
        plugin("Continue Watching", "0.1.1", "Superceded", "a286cbd2ce2246adad0fd49491cce52a")
        plugin("Continue Watching", "0.2.0", "Active", "a286cbd2-ce22-46ad-ad0f-d49491cce52a")
    ])
    cw = rowFor(rows, "continueWatching")
    eq(t, "active copy version", cw.version, "0.2.0")
    eq(t, "active copy badge", cw.badge.status, "active")
end sub

sub testSkipSegments(t as object)
    three = ServerPlugins_skipSegmentsRow([
        plugin("Intro Skipper", "12.0.6", "Active", "c83d86bba1e04c35a113e2101cf4ee6b")
        plugin("TheIntroDB", "1.3.0", "Active", "c9e41b95-63e4-45e2-9db6-b83df21ae5e7")
        plugin("Segment Editor", "12.0.20", "Active", "ace21d44a4e54a85ae75acd2e24a9574")
    ])
    eq(t, "three providers", ServerPlugins_badgeLabel(three.badge), "3 providers")
    eq(t, "three line", three.providerLine, "Intro Skipper 12.0.6" + dot() + "TheIntroDB 1.3.0" + dot() + "Segment Editor 12.0.20")
    eq(t, "three detail", three.detail, "Skip Intro / Skip Credits buttons")

    one = ServerPlugins_skipSegmentsRow([plugin("Segment Editor", "12.0.20", "Active", "ace21d44a4e54a85ae75acd2e24a9574")])
    eq(t, "one provider", ServerPlugins_badgeLabel(one.badge), "1 provider")
    eq(t, "one line", one.providerLine, "Segment Editor 12.0.20")

    restarting = ServerPlugins_skipSegmentsRow([
        plugin("Intro Skipper", "12.0.6", "Malfunctioned", "c83d86bba1e04c35a113e2101cf4ee6b")
        plugin("TheIntroDB", "1.3.0", "Restart", "c9e41b9563e445e29db6b83df21ae5e7")
    ])
    eq(t, "best provider status", restarting.badge.status, "restart")
    eq(t, "best provider detail", restarting.detail, "Skip Intro and Skip Credits won't appear until Jellyfin restarts")

    none = ServerPlugins_skipSegmentsRow([plugin("Other", "1", "Active", "1234")])
    eq(t, "no provider", none.badge.kind, "notInstalled")
    eq(t, "no provider line", none.providerLine, "")
end sub

function liveServer() as object
    return [
        plugin("Sashimi Lists", "0.1.0", "Active", "d95b448462cb487392c566a65b86b420")
        plugin("Channels", "0.11.0", "Active", "7a3f1c925d644b089f216c8e5b0a4d73")
        plugin("Continue Watching", "0.2.0", "Active", "a286cbd2ce2246adad0fd49491cce52a")
        plugin("Theme Songs", "1.0.4", "Active", "d8d1d1a14d9e4d559a2e0a0a1f5b7c31")
        plugin("Intro Skipper", "12.0.6", "Active", "c83d86bba1e04c35a113e2101cf4ee6b")
    ]
end function

sub testSummary(t as object)
    eq(t, "all found", ServerPlugins_summaryText(true, "Media", ServerPlugins_adminRows(liveServer())), "5 of 5 found on Media")
    eq(t, "server line", ServerPlugins_serverLine("Media", "12.4.0"), "Media" + dot() + "Jellyfin 12.4.0")
    eq(t, "server line without version", ServerPlugins_serverLine("Media", ""), "Media")

    installed = liveServer()
    installed[1] = plugin("Channels", "0.11.0", "Malfunctioned", "7a3f1c925d644b089f216c8e5b0a4d73")
    installed.Delete(3)
    eq(t, "needs attention", ServerPlugins_summaryText(true, "Media", ServerPlugins_adminRows(installed)), "4 of 5 found on Media" + dot() + "1 needs attention")
    installed[0] = plugin("Sashimi Lists", "0.1.0", "Disabled", "d95b448462cb487392c566a65b86b420")
    eq(t, "two need attention", ServerPlugins_summaryText(true, "Media", ServerPlugins_adminRows(installed)), "4 of 5 found on Media" + dot() + "2 need attention")
end sub

sub testNonAdmin(t as object)
    rows = ServerPlugins_probedRows({ lists: "detected", channels: "detected", continueWatching: "notDetected" })
    eq(t, "non-admin summary", ServerPlugins_summaryText(false, "Media", rows), "2 of 3 detected on Media")
    eq(t, "non-admin badges", badgeKinds(rows), "detected,detected,notDetected,adminOnly,adminOnly")
    eq(t, "not detected detail", rows[2].detail, "Continue Watching falls back to the app's own order until this is installed")
    eq(t, "admin-only detail", rows[3].detail, "Theme music on show and movie pages")
    eq(t, "no version for non-admins", ServerPlugins_versionText(rows[2]), "")
    ' The three probes, and only those: Theme Songs and segments have none.
    probes = []
    for each p in ServerPlugins_catalog()
        if p.probe <> "" then probes.push(p.probe)
    end for
    eq(t, "probe routes", probes.Join(","), "/SashimiLists/Owners,/VirtualChannels,/ContinueWatching?limit=1")
    eq(t, "footnote", ServerPlugins_nonAdminFootnote(), "Versions are visible to server admins.")
end sub

sub testProbeAndAdminOutcome(t as object)
    eq(t, "200 detected", ServerPlugins_probeResult(200), "detected")
    eq(t, "204 detected", ServerPlugins_probeResult(204), "detected")
    eq(t, "403 detected", ServerPlugins_probeResult(403), "detected")
    eq(t, "404 not detected", ServerPlugins_probeResult(404), "notDetected")
    eq(t, "500 failed", ServerPlugins_probeResult(500), "failed")
    eq(t, "timeout failed", ServerPlugins_probeResult(0), "failed")
    eq(t, "never started failed", ServerPlugins_probeResult(-1), "failed")
    eq(t, "401 failed", ServerPlugins_probeResult(401), "failed")
    eq(t, "admin 200 rows", ServerPlugins_adminOutcome(200), "rows")
    eq(t, "stale admin probes", ServerPlugins_adminOutcome(403), "probe")
    eq(t, "admin offline fails", ServerPlugins_adminOutcome(0), "failed")
    eq(t, "admin 500 fails", ServerPlugins_adminOutcome(500), "failed")
end sub

sub testSubtitleStates(t as object)
    eq(t, "not asked", ServerPlugins_subtitle(invalid), "Checking your server…")
    eq(t, "loading", ServerPlugins_subtitle({ loading: true }), "Checking your server…")
    eq(t, "failed", ServerPlugins_subtitle({ failed: true }), "Couldn't check your server")
    report = { isAdmin: true, serverName: "Home", rows: ServerPlugins_adminRows([plugin("Sashimi Lists", "0.1.0", "Active", "d95b4484-62cb-4873-92c5-66a65b86b420"), plugin("Channels", "0.11.0", "Malfunctioned", "7a3f1c925d644b089f216c8e5b0a4d73")]) }
    eq(t, "admin report", ServerPlugins_subtitle(report), "2 of 5 found on Home" + dot() + "1 needs attention")
    report.serverName = ""
    eq(t, "admin report, unnamed server", ServerPlugins_subtitle(report), "2 of 5 found on your server" + dot() + "1 needs attention")
    report.isAdmin = false
    eq(t, "unnamed server", ServerPlugins_subtitle(report), "2 of 5 detected on your server" + dot() + "1 needs attention")
    eq(t, "header, unnamed server", ServerPlugins_serverLine("", "12.4.0"), "your server" + dot() + "Jellyfin 12.4.0")
    eq(t, "error title", ServerPlugins_errorTitle(), "Couldn't reach your server")
    eq(t, "error detail", ServerPlugins_errorDetail(), "Plugin status is unknown until it answers. Select to try again.")
end sub

sub testServerNameAndVersionColumn(t as object)
    eq(t, "public name", ServerPlugins_serverName({ ServerName: "Media", Version: "12.4.0" }), "Media")
    eq(t, "empty public name", ServerPlugins_serverName({ ServerName: "" }), "")
    eq(t, "no public info", ServerPlugins_serverName(invalid), "")
    eq(t, "public version", ServerPlugins_serverVersion({ Version: "12.4.0" }), "12.4.0")
    eq(t, "no public version", ServerPlugins_serverVersion(invalid), "")
end sub
