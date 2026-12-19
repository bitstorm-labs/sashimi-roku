' Off-device tests for source/utils/SearchServers.bs: Search across every
' added server -- which servers are asked and how, the per-server groups
' (active first, then saved order; a server with no answer, a failure or no
' results has no group), the status line and the server pills.

sub main()
    t = { passed: 0, failed: 0 }

    jfA = { id: "a", url: "https://media.example/", token: "tA", userId: "uA", userName: "viewer" }
    jfB = { id: "b", url: "http://other.example", token: "tB", userId: "uB" }
    plex = { id: "p", kind: "plex", name: "Living Room", url: "", token: "acct", userId: "1", uri: "https://plex.example:32400", accessToken: "srvTok" }
    expired = { id: "e", url: "https://old.example", token: "", userId: "uE" }
    unresolved = { id: "u", kind: "plex", name: "Cabin", url: "", token: "acct", userId: "1", uri: "", accessToken: "srvTok" }
    list = [jfA, plex, expired, jfB, unresolved]

    tg = SearchServers_targets(list, "b")
    eq(t, "usable servers only", tg.Count(), 3)
    eq(t, "active server first", tg[0].id, "b")
    ok(t, "active is asked through the active session", tg[0].active = true and tg[0].server = invalid)
    eq(t, "then saved order (1)", tg[1].id, "a")
    eq(t, "then saved order (2)", tg[2].id, "p")
    eq(t, "plex target kind", tg[2].kind, "plex")
    ok(t, "plex asked at its connection with its own token", tg[2].server.url = "https://plex.example:32400" and tg[2].server.token = "srvTok" and tg[2].server.kind = "plex")
    ok(t, "jellyfin asked with its own login", tg[1].server.url = "https://media.example/" and tg[1].server.token = "tA" and tg[1].server.userId = "uA" and tg[1].server.kind = "jellyfin")

    one = SearchServers_targets([jfA], "a")
    eq(t, "single server: one target", one.Count(), 1)
    noList = SearchServers_targets(invalid, "x")
    eq(t, "no saved list: the active session alone", noList.Count(), 1)

    ' Requests
    r = SearchServers_request(tg[0], "dune")
    ok(t, "active request has no server override", r.server = invalid and r.timeoutMs = invalid and r.query = "dune" and r.action = "search")
    r = SearchServers_request(tg[2], "dune")
    ok(t, "other request names its server and a shorter wait", r.server <> invalid and r.timeoutMs = 8000 and r.serverId = "p")

    ' Labels
    eq(t, "jellyfin label drops scheme and slash", SearchServers_label(jfA), "media.example")
    eq(t, "plex label is its name", SearchServers_label(plex), "Living Room")
    eq(t, "unknown label", SearchServers_label(invalid), "Server")

    ' Groups
    answers = {}
    eq(t, "nothing answered yet: no groups", SearchServers_groups(tg, answers).Count(), 0)
    answers["p"] = { success: true, items: [item("x1"), item("x2")] }
    g = SearchServers_groups(tg, answers)
    eq(t, "a server may answer first", g.Count(), 1)
    answers["b"] = { success: true, items: [item("b1")] }
    answers["a"] = { success: false, items: [] }
    g = SearchServers_groups(tg, answers)
    eq(t, "failed server omitted", g.Count(), 2)
    eq(t, "active group first whatever answered first", g[0].id, "b")
    eq(t, "other group second", g[1].label, "Living Room")
    ok(t, "not all failed", not SearchServers_allFailed(tg, answers))
    eq(t, "answered count", SearchServers_answeredCount(tg, answers), 3)
    eq(t, "status line names each group", SearchServers_statusLine(g, "dune"), "3 results for " + Chr(34) + "dune" + Chr(34) + " " + Chr(183) + " 1 on other.example " + Chr(183) + " 2 on Living Room")
    eq(t, "pills name the server when several groups show", SearchServers_cardPills(g, g[1])[0], "Living Room")
    eq(t, "every item for Seerr", SearchServers_allItems(g).Count(), 3)

    answers["p"] = { success: true, items: [] }
    g = SearchServers_groups(tg, answers)
    eq(t, "server with no results has no group", g.Count(), 1)
    eq(t, "one group: plain status line", SearchServers_statusLine(g, "dune"), "1 results for " + Chr(34) + "dune" + Chr(34))
    eq(t, "one group: no pills", SearchServers_cardPills(g, g[0]).Count(), 0)

    failedAll = { b: { success: false, items: [] }, a: { success: false, items: [] }, p: { success: false, items: [] } }
    ok(t, "every server failed", SearchServers_allFailed(tg, failedAll))
    partial = { b: { success: false, items: [] } }
    ok(t, "still waiting is not all failed", not SearchServers_allFailed(tg, partial))

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

function item(id as string) as object
    return { Id: id, Name: id, Type: "Movie" }
end function

sub ok(t as object, name as string, cond as boolean)
    if cond
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name
    end if
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected '"; expected; "' got '"; actual; "'"
    end if
end sub
