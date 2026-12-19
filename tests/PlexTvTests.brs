' Off-device tests for source/utils/PlexTv.bs: reading plex.tv's resources
' list into servers, ordering a server's connections, and the request
' headers. The fixture is synthetic (the real answer has tokens and hosts).

sub main()
    t = { passed: 0, failed: 0 }

    testParseResources(t)
    testOrderConnections(t)
    testOrderRemoteOnly(t)
    testOrderAllFail(t)
    testPreselect(t)
    testHeaders(t)
    testParseSparse(t)
    testClearsSignIn(t)
    testParseUser(t)
    testIdentityMatches(t)
    testServerTag(t)
    testAddLabel(t)
    testPreferFirst(t)
    testRaceWinner(t)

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

function fixture() as object
    return [
        {
            name: "Home Server", provides: "server", clientIdentifier: "aaaaaaaa", accessToken: "TOKEN-A"
            owned: true, presence: true, sourceTitle: invalid
            connections: [
                { protocol: "https", uri: "https://10-0-0-5.0123abcd.plex.direct:32400", local: true, relay: false }
                { protocol: "https", uri: "https://203-0-113-9.0123abcd.plex.direct:32400", local: false, relay: false }
                { protocol: "https", uri: "https://10-9-9-9.0123abcd.plex.direct:8443", local: false, relay: true }
                { protocol: "http", uri: "http://203.0.113.9:32400", local: false, relay: false }
            ]
        }
        {
            name: "Friend Server", provides: "server,client", clientIdentifier: "bbbbbbbb", accessToken: "TOKEN-B"
            owned: false, presence: true, sourceTitle: "friendname"
            connections: [
                { protocol: "https", uri: "https://10-9-9-9.0123abcd.plex.direct:8443", local: false, relay: true }
                { protocol: "https", uri: "https://198-51-100-7.0123abcd.plex.direct:32400", local: false, relay: false }
            ]
        }
        {
            name: "Sleeping Server", provides: "server", clientIdentifier: "cccccccc", accessToken: "TOKEN-C"
            owned: false, presence: false, sourceTitle: "other"
            connections: []
        }
        {
            name: "Living Room", provides: "client,player", clientIdentifier: "dddddddd", accessToken: "TOKEN-D"
            owned: true, presence: true, connections: []
        }
    ]
end function

sub testParseResources(t as object)
    list = PlexTv_parseResources(fixture())
    eq(t, "count (player dropped)", list.count(), 3)
    eq(t, "name", list[0].name, "Home Server")
    eq(t, "machineId", list[0].machineId, "aaaaaaaa")
    eq(t, "accessToken", list[0].accessToken, "TOKEN-A")
    eq(t, "owned", list[0].owned, true)
    eq(t, "owner of own", list[0].ownerName, "")
    eq(t, "online", list[0].online, true)
    eq(t, "conns", list[0].connections.count(), 4)
    eq(t, "conn uri", list[0].connections[0].uri, "https://10-0-0-5.0123abcd.plex.direct:32400")
    eq(t, "conn local", list[0].connections[0].local, true)
    eq(t, "conn relay", list[0].connections[2].relay, true)
    eq(t, "shared owned", list[1].owned, false)
    eq(t, "shared owner", list[1].ownerName, "friendname")
    eq(t, "shared machine", list[1].machineId, "bbbbbbbb")
    eq(t, "offline", list[2].online, false)
    eq(t, "not an array", PlexTv_parseResources("x").count(), 0)
    eq(t, "invalid", PlexTv_parseResources(invalid).count(), 0)
    eq(t, "url", PlexTv_resourcesUrl(), "https://clients.plex.tv/api/v2/resources?includeHttps=1&includeRelay=1")
end sub

sub testOrderConnections(t as object)
    order = PlexTv_orderConnections(PlexTv_parseResources(fixture())[0].connections)
    eq(t, "count (http remote dropped)", order.count(), 3)
    eq(t, "local first", order[0], "https://10-0-0-5.0123abcd.plex.direct:32400")
    eq(t, "remote second", order[1], "https://203-0-113-9.0123abcd.plex.direct:32400")
    eq(t, "relay last", order[2], "https://10-9-9-9.0123abcd.plex.direct:8443")
end sub

sub testOrderRemoteOnly(t as object)
    order = PlexTv_orderConnections(PlexTv_parseResources(fixture())[1].connections)
    eq(t, "count", order.count(), 2)
    eq(t, "remote before relay", order[0], "https://198-51-100-7.0123abcd.plex.direct:32400")
    eq(t, "relay after", order[1], "https://10-9-9-9.0123abcd.plex.direct:8443")
end sub

sub testOrderAllFail(t as object)
    eq(t, "empty", PlexTv_orderConnections([]).count(), 0)
    eq(t, "invalid", PlexTv_orderConnections(invalid).count(), 0)
    eq(t, "only http remote", PlexTv_orderConnections([{ uri: "http://203.0.113.9:32400", local: false, relay: false }]).count(), 0)
end sub

sub testPreselect(t as object)
    list = PlexTv_parseResources(fixture())
    eq(t, "owned", PlexTv_preselect(list[0]), true)
    eq(t, "shared online", PlexTv_preselect(list[1]), true)
    eq(t, "shared offline", PlexTv_preselect(list[2]), false)
    ' The account's own server, offline: not ticked (Add could not reach it).
    eq(t, "owned offline", PlexTv_preselect({ owned: true, online: false }), false)
end sub

sub testHeaders(t as object)
    h = PlexTv_headers("client-1", "1.2.3", "TOKEN")
    eq(t, "count", h.count(), 7)
    eq(t, "accept", h["Accept"], "application/json")
    eq(t, "token", h["X-Plex-Token"], "TOKEN")
    eq(t, "product", h["X-Plex-Product"], "Sashimi")
    eq(t, "version", h["X-Plex-Version"], "1.2.3")
    eq(t, "platform", h["X-Plex-Platform"], "Roku")
    eq(t, "client id", h["X-Plex-Client-Identifier"], "client-1")
    eq(t, "device", h["X-Plex-Device-Name"], "Sashimi (Roku)")
    eq(t, "no token", PlexTv_headers("c", "1", "").count(), 6)
end sub

sub testParseSparse(t as object)
    list = PlexTv_parseResources([{ provides: "server" }, invalid, { provides: "server", connections: invalid }])
    eq(t, "sparse kept", list.count(), 2)
    eq(t, "sparse conns", list[0].connections.count(), 0)
    eq(t, "sparse name", list[0].name, "")
    ' No presence field is not offline (Apple: "missing presence is not
    ' shown as offline"); only presence: false is.
    eq(t, "sparse online", list[0].online, true)
    eq(t, "missing presence ticked", PlexTv_preselect(list[0]), true)
    eq(t, "missing presence tag", PlexTv_serverTag(list[0]), "Shared")
    eq(t, "explicit false offline", PlexTv_parseResources([{ provides: "server", presence: false }])[0].online, false)
end sub

' A refused account token ends the sign-in only when someone asked for the
' servers (the sign-in pick list); Switch Server's background fetch of the
' account's unsaved servers must never sign the Roku out of Plex.
sub testClearsSignIn(t as object)
    eq(t, "user-initiated 401 clears", PlexTv_clearsSignIn(401, false), true)
    eq(t, "user-initiated 403 clears", PlexTv_clearsSignIn(403, false), true)
    eq(t, "background 401 keeps the sign-in", PlexTv_clearsSignIn(401, true), false)
    eq(t, "background 403 keeps the sign-in", PlexTv_clearsSignIn(403, true), false)
    eq(t, "an outage never clears", PlexTv_clearsSignIn(500, false), false)
    eq(t, "a timeout never clears", PlexTv_clearsSignIn(0, false), false)
    eq(t, "success never clears", PlexTv_clearsSignIn(200, false), false)
end sub

sub testParseUser(t as object)
    u = PlexTv_parseUser({ id: 12345, username: "someone", title: "Display" })
    eq(t, "user id", u.id, "12345")
    eq(t, "user name", u.username, "someone")
    eq(t, "title fallback", PlexTv_parseUser({ id: 7, title: "Display" }).username, "Display")
    eq(t, "string id", PlexTv_parseUser({ id: "9", username: "x" }).id, "9")
    eq(t, "no id", PlexTv_parseUser({ username: "x" }), invalid)
    eq(t, "not an object", PlexTv_parseUser("x"), invalid)
end sub

sub testIdentityMatches(t as object)
    ok = { MediaContainer: { machineIdentifier: "aaaaaaaa" } }
    eq(t, "same machine", PlexTv_identityMatches(ok, "aaaaaaaa"), true)
    eq(t, "other machine", PlexTv_identityMatches(ok, "bbbbbbbb"), false)
    eq(t, "no id asked", PlexTv_identityMatches(ok, ""), true)
    ' Away from home the server's private address may belong to some other
    ' device that answers 200: without the right machine id it never wins the
    ' race (it would then get the server's token, in clear on plain http).
    eq(t, "no id answered", PlexTv_identityMatches({ MediaContainer: {} }, "aaaaaaaa"), false)
    eq(t, "no body", PlexTv_identityMatches(invalid, "aaaaaaaa"), false)
    eq(t, "not json", PlexTv_identityMatches("<html>router</html>", "aaaaaaaa"), false)
end sub

sub testServerTag(t as object)
    list = PlexTv_parseResources(fixture())
    eq(t, "yours", PlexTv_serverTag(list[0]), "Yours")
    eq(t, "shared", PlexTv_serverTag(list[1]), "Shared by " + list[1].ownerName)
    eq(t, "offline", PlexTv_serverTag(list[2]), "Offline")
    eq(t, "shared no owner", PlexTv_serverTag({ online: true, owned: false, ownerName: "" }), "Shared")
end sub

sub testAddLabel(t as object)
    eq(t, "none", PlexTv_addLabel(0), "Add servers")
    eq(t, "one", PlexTv_addLabel(1), "Add 1 server")
    eq(t, "two", PlexTv_addLabel(2), "Add 2 servers")
    eq(t, "unreachable", PlexTv_unreachableText("Basement"), "Couldn't reach Basement. Check it's on.")
end sub

' The address that answered last time is tried first; one no longer in the
' list is not added back.
sub testPreferFirst(t as object)
    ordered = ["http://10.0.0.5:32400", "https://10-0-0-5.0123abcd.plex.direct:32400", "https://relay.example.test:8443"]
    got = PlexTv_preferFirst(ordered, "https://10-0-0-5.0123abcd.plex.direct:32400")
    eq(t, "saved first", got.join("|"), "https://10-0-0-5.0123abcd.plex.direct:32400|http://10.0.0.5:32400|https://relay.example.test:8443")
    eq(t, "already first", PlexTv_preferFirst(ordered, ordered[0]).join("|"), ordered.join("|"))
    eq(t, "unknown kept out", PlexTv_preferFirst(ordered, "https://gone.example.test").join("|"), ordered.join("|"))
    eq(t, "empty saved", PlexTv_preferFirst(ordered, "").join("|"), ordered.join("|"))
    eq(t, "invalid saved", PlexTv_preferFirst(ordered, invalid).join("|"), ordered.join("|"))
end sub

' Every address is probed at once. Away from home the private address
' never answers and a stale public one may not either: the live public one
' must still win (1.9.0: a Roku on another network could not add the server).
sub testRaceWinner(t as object)
    lan = "https://10-0-0-5.x.plex.direct:32400"
    stale = "https://198-51-100-1.x.plex.direct:32401"
    live = "https://203-0-113-9.x.plex.direct:32401"
    rel = "https://10-9-9-9.x.plex.direct:8443"
    ordered = [lan, stale, live, rel]
    relay = PlexTv_relaySet([{ uri: lan, local: true }, { uri: stale }, { uri: live }, { uri: rel, relay: true }])
    eq(t, "relay set", relay.DoesExist(rel) and relay.Count() = 1, true)
    eq(t, "nothing yet", PlexTv_raceWinner(ordered, relay, {}, {}), "")
    ' The live remote answers while LAN and the stale one are still hanging.
    ans = {}
    ans[live] = true
    eq(t, "live remote wins before dead ones time out", PlexTv_raceWinner(ordered, relay, ans, ans), live)
    ' At home: LAN answers first and wins.
    home = {}
    home[lan] = true
    eq(t, "lan wins", PlexTv_raceWinner(ordered, relay, home, home), lan)
    ' Both answered: the better-ranked one.
    both = {}
    both[lan] = true
    both[live] = true
    eq(t, "rank breaks a tie", PlexTv_raceWinner(ordered, relay, both, both), lan)
    ' Only the relay answered: wait while a direct address may still answer.
    r = {}
    r[rel] = true
    eq(t, "relay waits for direct ones", PlexTv_raceWinner(ordered, relay, r, r), "")
    all = {}
    for each u in ordered
        all[u] = true
    end for
    eq(t, "relay once direct ones failed", PlexTv_raceWinner(ordered, relay, r, all), rel)
    eq(t, "none answered", PlexTv_raceWinner(ordered, relay, {}, all), "")
    eq(t, "no addresses", PlexTv_raceWinner([], {}, {}, {}), "")
end sub
