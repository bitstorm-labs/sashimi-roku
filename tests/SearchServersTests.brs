' Off-device tests for source/utils/SearchServers.bs: Search across every
' added server -- which servers are asked and how, and Apple's cards: one
' card per title across servers (type | year | folded name), Apple's order
' (first appearance in saved-server order; Movies, TV Shows, other), the
' active server first among a card's sources, the "N servers" badge.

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

    ' Cards. Saved order is a, p, b (b active).
    answers = {}
    eq(t, "nothing answered yet: no cards", SearchServers_cards(tg, answers).Count(), 0)
    answers["p"] = { success: true, items: [show("Dune: Prophecy", 2024, "p1"), movie("Dune", 2021, "p2")] }
    c = SearchServers_cards(tg, answers)
    eq(t, "a server may answer first", c.Count(), 2)
    eq(t, "movies before shows", c[0].type, "Movie")

    answers["b"] = { success: true, items: [movie("Dune", 2021, "b9"), movie("Dune", 1984, "b2")] }
    answers["a"] = { success: true, items: [movie("Dune Drifter", 2020, "a1"), movie("DUNE", 2021, "a5")] }
    c = SearchServers_cards(tg, answers)
    eq(t, "same title on three servers is one card", c.Count(), 4)
    ' a comes first in saved order, so its titles lead; then p's, then b's.
    eq(t, "first appearance in saved order (1)", c[0].sources[0].item.Name, "Dune Drifter")
    eq(t, "first appearance in saved order (2)", c[1].key, "Movie|2021|dune")
    eq(t, "then a title only a later server has", c[2].sources[0].item.Id, "b2")
    eq(t, "shows after every movie", c[3].type, "Series")
    dune = c[1]
    eq(t, "merged card has a source per server", dune.sources.Count(), 3)
    eq(t, "active server's copy first", dune.sources[0].serverId, "b")
    ok(t, "active source is marked", dune.sources[0].active = true and dune.sources[0].item.Id = "b9")
    eq(t, "then by server name (1)", dune.sources[1].label, "Living Room")
    eq(t, "then by server name (2)", dune.sources[2].label, "media.example")
    eq(t, "badge counts servers", SearchServers_cardPills(dune)[0], "3 servers")
    eq(t, "one server: no badge", SearchServers_cardPills(c[0]).Count(), 0)
    eq(t, "different year is another title", c[2].key, "Movie|1984|dune")
    eq(t, "every copy goes to Seerr", SearchServers_allItems(c).Count(), 6)

    ' Not on the active server: the card opens on the first other source by name.
    answers["b"] = { success: true, items: [] }
    c = SearchServers_cards(tg, answers)
    eq(t, "no active copy: first source by name", c[1].sources[0].label, "Living Room")
    ok(t, "and it is not the active one", c[1].sources[0].active = false)

    ' Two copies on one server: the better one stays.
    better = { a: { success: true, items: [movie("Heat", 1995, "z9"), movie("Heat", 1995, "a3")] } }
    c = SearchServers_cards(tg, better)
    eq(t, "one card for two copies on one server", c.Count(), 1)
    eq(t, "tie keeps the lower id", c[0].sources[0].item.Id, "a3")

    ' Failures contribute nothing.
    answers = { a: { success: false, items: [] }, b: { success: true, items: [movie("X", 2000, "b1")] } }
    eq(t, "failed server adds nothing", SearchServers_cards(tg, answers).Count(), 1)
    ok(t, "not all failed", not SearchServers_allFailed(tg, answers))
    eq(t, "answered count", SearchServers_answeredCount(tg, answers), 2)

    ' Others after movies and shows.
    mixed = { b: { success: true, items: [{ Id: "v", Name: "Clip", Type: "Video" }, show("S", 2001, "s"), movie("M", 2002, "m")] } }
    c = SearchServers_cards(tg, mixed)
    ok(t, "Movies, TV Shows, then other", c[0].type = "Movie" and c[1].type = "Series" and c[2].type = "Video")

    ' What OK does: never a switch on one press.
    activeSrc = { serverId: "b", active: true }
    eq(t, "active copy opens here", SearchServers_openAction(activeSrc, tg[0]).how, "open")
    act = SearchServers_openAction({ serverId: "a", active: false }, tg[1])
    eq(t, "jellyfin copy opens pinned", act.how, "pinned")
    ok(t, "pin carries that server's own login", act.server.id = "a" and act.server.url = "https://media.example/" and act.server.token = "tA" and act.server.userId = "uA")
    eq(t, "pin name falls back to the url", act.server.name, "https://media.example/")
    act = SearchServers_openAction({ serverId: "p", active: false }, tg[2])
    eq(t, "plex copy asks first", act.how, "confirm")
    ok(t, "confirm names the server", act.serverId = "p" and act.label = "Living Room")
    eq(t, "unknown server: nothing opens", SearchServers_openAction({ serverId: "z", active: false }, invalid).how, "none")

    failedAll = { b: { success: false, items: [] }, a: { success: false, items: [] }, p: { success: false, items: [] } }
    ok(t, "every server failed", SearchServers_allFailed(tg, failedAll))
    partial = { b: { success: false, items: [] } }
    ok(t, "still waiting is not all failed", not SearchServers_allFailed(tg, partial))

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

function movie(name as string, year as integer, id as string) as object
    return { Id: id, Name: name, Type: "Movie", ProductionYear: year }
end function

function show(name as string, year as integer, id as string) as object
    return { Id: id, Name: name, Type: "Series", ProductionYear: year }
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
