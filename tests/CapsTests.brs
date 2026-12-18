' Off-device tests for source/utils/Caps.bs, Theme.bs and ServerKind.bs, run
' by tests/run.js against the transpiled modules: which features a server kind
' offers, its accent colours, and the pure saved-server helpers.

sub main()
    t = { passed: 0, failed: 0 }

    testCapsJellyfin(t)
    testCapsPlex(t)
    testThemeColours(t)
    testKindOf(t)
    testDuplicatePlex(t)
    testDestinations(t)
    testServerLabels(t)
    testHiddenKey(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    same = false
    if type(actual) = type(expected)
        same = (actual = expected)
    end if
    if same
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

function capKeys() as object
    return ["channels", "wrapped", "lists", "watchlist", "favorites", "adminDashboard", "quickConnect", "serverPlugins", "settingsSync", "remoteControl", "trickplay", "adaptiveQuality", "requests"]
end function

sub testCapsJellyfin(t as object)
    for each kind in ["jellyfin", "", "something-else"]
        caps = Caps_forKind(kind)
        for each k in capKeys()
            eq(t, "jellyfin " + kind + " " + k, caps[k], true)
        end for
    end for
    eq(t, "no extra keys", Caps_forKind("jellyfin").count(), capKeys().count())
end sub

sub testCapsPlex(t as object)
    caps = Caps_forKind("plex")
    for each k in capKeys()
        eq(t, "plex " + k, caps[k], (k = "requests"))
    end for
    eq(t, "isPlex plex", Caps_isPlex("plex"), true)
    eq(t, "isPlex jellyfin", Caps_isPlex("jellyfin"), false)
    eq(t, "isPlex empty", Caps_isPlex(""), false)
end sub

sub testThemeColours(t as object)
    eq(t, "accent jf", Theme_accent("jellyfin"), "#8C5CC7FF")
    eq(t, "accent plex", Theme_accent("plex"), "#E5A00DFF")
    eq(t, "bright jf", Theme_accentBright("jellyfin"), "#BD3EEDFF")
    eq(t, "bright plex", Theme_accentBright("plex"), "#E5A00DFF")
    eq(t, "on jf", Theme_onAccent("jellyfin"), "#FFFFFFFF")
    eq(t, "on plex", Theme_onAccent("plex"), "#111111FF")
    eq(t, "suffix jf", Theme_assetSuffix("jellyfin"), "")
    eq(t, "suffix plex", Theme_assetSuffix("plex"), "_plex")
    eq(t, "accent unknown", Theme_accent(""), "#8C5CC7FF")
end sub

sub testThemeImage(t as object)
    eq(t, "jf nine-patch untouched", Theme_image("pkg:/images/focus_ring_r8.9.png", "jellyfin"), "pkg:/images/focus_ring_r8.9.png")
    eq(t, "jf plain untouched", Theme_image("pkg:/images/nav_home_selected.png", "jellyfin"), "pkg:/images/nav_home_selected.png")
    eq(t, "unknown kind untouched", Theme_image("pkg:/images/circle_ring.png", ""), "pkg:/images/circle_ring.png")
    eq(t, "plex nine-patch", Theme_image("pkg:/images/focus_ring_r8.9.png", "plex"), "pkg:/images/focus_ring_r8_plex.9.png")
    eq(t, "plex plain", Theme_image("pkg:/images/nav_home_selected.png", "plex"), "pkg:/images/nav_home_selected_plex.png")
    eq(t, "plex no extension", Theme_image("x", "plex"), "x")
end sub

sub testKindOf(t as object)
    eq(t, "empty entry", ServerKind_kindOf({}), "jellyfin")
    eq(t, "empty kind", ServerKind_kindOf({ kind: "" }), "jellyfin")
    eq(t, "plex", ServerKind_kindOf({ kind: "plex" }), "plex")
    eq(t, "invalid", ServerKind_kindOf(invalid), "jellyfin")
end sub

sub testDuplicatePlex(t as object)
    list = [
        { id: "a", url: "http://x", userId: "1" }
        { id: "b", kind: "plex", machineId: "aaaa", userId: "42" }
    ]
    eq(t, "same machine+account", ServerKind_isDuplicatePlex(list, "aaaa", "42"), true)
    eq(t, "other account", ServerKind_isDuplicatePlex(list, "aaaa", "43"), false)
    eq(t, "other machine", ServerKind_isDuplicatePlex(list, "bbbb", "42"), false)
    eq(t, "jellyfin entry never matches", ServerKind_isDuplicatePlex([{ id: "a", machineId: "aaaa", userId: "42" }], "aaaa", "42"), false)
end sub

' Side-menu and Home destinations a kind offers: SashimiTV, Lists, the
' Watchlist and the Dashboard are Jellyfin plugins / admin tools.
sub testDestinations(t as object)
    for each id in ["fintv", "lists", "watchlist", "dashboard", "wrapped"]
        eq(t, "plex hides " + id, Caps_showsDestination("plex", id), false)
        eq(t, "jellyfin shows " + id, Caps_showsDestination("jellyfin", id), true)
    end for
    for each id in ["home", "search", "requests", "settings", "lib:1", "cw", "hero", "library_1"]
        eq(t, "plex shows " + id, Caps_showsDestination("plex", id), true)
    end for
    eq(t, "plex list row", Caps_showsDestination("plex", "list_abc"), false)
    eq(t, "jellyfin list row", Caps_showsDestination("", "list_abc"), true)
    eq(t, "plex no filmography", Caps_hasFilmography("plex"), false)
    eq(t, "jellyfin filmography", Caps_hasFilmography("jellyfin"), true)
end sub

' The switcher's rows: "user • name" and the kind, as on the mockup.
sub testServerLabels(t as object)
    jf = { id: "a", url: "http://jf.example.test:8096", name: "http://jf.example.test:8096", userName: "sam" }
    own = { id: "b", kind: "plex", name: "Den", url: "", userName: "sam", owned: true }
    shared = { id: "c", kind: "plex", name: "Cabin", url: "", userName: "sam", owned: false }
    eq(t, "jellyfin kind", ServerKind_kindLabel(jf), "Jellyfin")
    eq(t, "plex kind", ServerKind_kindLabel(own), "Plex")
    eq(t, "shared plex kind", ServerKind_kindLabel(shared), "Plex " + Chr(183) + " shared")
    eq(t, "jellyfin name is its address", ServerKind_displayName(jf), "http://jf.example.test:8096")
    eq(t, "plex name", ServerKind_displayName(shared), "Cabin")
    eq(t, "jellyfin without name", ServerKind_displayName({ url: "http://x" }), "http://x")
    eq(t, "switch row", ServerKind_switchLabel(own, false), "sam " + Chr(8226) + " Den   " + Chr(8212) + "   Plex")
    eq(t, "active row", ServerKind_switchLabel(jf, true), "sam " + Chr(8226) + " http://jf.example.test:8096   " + Chr(8212) + "   Jellyfin (active)")
end sub

' Remove from Continue Watching's local list: a Plex server's is keyed by its
' saved entry (its address changes with the connection that answers, and its
' item ids are small numbers every server reuses); Jellyfin's key is as before.
sub testHiddenKey(t as object)
    eq(t, "jellyfin keeps url key", ServerKind_hiddenServerKey("jellyfin", "id1", "http://jf:8096"), "http://jf:8096")
    eq(t, "plex by entry id", ServerKind_hiddenServerKey("plex", "id1", "https://a.example.test:32400"), "plex:id1")
    eq(t, "plex servers differ", ServerKind_hiddenServerKey("plex", "id1", "u") <> ServerKind_hiddenServerKey("plex", "id2", "u"), true)
end sub
