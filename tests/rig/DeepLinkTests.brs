' A deep link through the real scene: MainScene's launchArgs, the detail
' screen that resolves it, the JellyfinApi task's requests, and the player
' (or the error) it ends in. On Plex, first the server's address.

sub main()
    t = { passed: 0, failed: 0 }
    testMovie(t)
    testWhileRunning(t)
    testSeriesNextUp(t)
    testSeriesFullyWatched(t)
    testSeriesWithNothing(t)
    testSeason(t)
    testBadLinks(t)
    testAfterSignIn(t)
    testPlexMovie(t)
    testPlexSeries(t)
    testPlexAddressRace(t)
    testPlexNoAddress(t)
    finish(t)
end sub

' ---------- Jellyfin ----------

function signedIn() as object
    rig = newRig()
    rig.store("auth", "serverUrl", "https://jelly.test")
    rig.store("auth", "authToken", "tok")
    rig.store("auth", "userId", "u1")
    rig.store("auth", "userName", "tester")
    quiet(rig)
    return rig
end function

' Home and the side menu ask for plenty that no link depends on.
sub quiet(rig as object)
    rig.on("GET", "", [{ code: 404 }])
    rig.on("POST", "", [{ code: 404 }])
    rig.on("GET", "/Users/u1/Views", [{ body: { "Items": [] } }])
end sub

sub hasItem(rig as object, item as object)
    rig.on("GET", "/Users/u1/Items/" + item["Id"] + "?", [{ body: item }])
    streams = [{ "Type": "Video", "Index": 0, "Codec": "h264", "Width": 1920, "Height": 1080 }, { "Type": "Audio", "Index": 1, "Codec": "aac" }]
    rig.on("POST", "/Items/" + item["Id"] + "/PlaybackInfo", [{ body: { "PlaySessionId": "s-" + item["Id"], "MediaSources": [{ "Id": item["Id"], "Container": "mp4", "MediaStreams": streams }] } }])
end sub

function launch(rig as object, args as dynamic) as object
    scene = CreateObject("roSGNode", "MainScene")
    if args <> invalid then scene.launchArgs = args
    rig.run()
    return scene
end function

' The scene's screens of one kind, oldest first.
function screens(scene as object, kind as string) as object
    out = []
    for i = 0 to scene.getChildCount() - 1
        if scene.getChild(i).subtype() = kind then out.push(scene.getChild(i))
    end for
    return out
end function

function lastVideo(scene as object) as dynamic
    players = screens(scene, "PlayerScreen")
    if players.Count() = 0 then return invalid
    return players[players.Count() - 1].findNode("video")
end function

' Playing: one player over the detail screen, its Video started on a url of
' that item.
sub plays(t as object, name as string, scene as object, urlPart as string)
    eq(t, name + ": one player over one detail screen", [screens(scene, "PlayerScreen").Count(), screens(scene, "MediaDetailScreen").Count()], [1, 1])
    v = lastVideo(scene)
    if v = invalid then return
    eq(t, name + ": started", v.control, "play")
    if v.content = invalid
        eq(t, name + ": has content", false, true)
        return
    end if
    has(t, name + ": the right file", v.content.url, urlPart)
end sub

' Cert 5.2: an error, and Home on screen.
sub failsToHome(t as object, name as string, scene as object, rig as object)
    eq(t, name + ": says so", rig.global().toastMessage, { message: "That content isn't available" })
    eq(t, name + ": back at Home", [screens(scene, "PlayerScreen").Count(), screens(scene, "MediaDetailScreen").Count(), screens(scene, "HomeScreen")[0].visible], [0, 0, true])
end sub

sub testMovie(t as object)
    rig = signedIn()
    hasItem(rig, { "Id": "film1", "Type": "Movie", "Name": "A Film", "UserData": { "PlaybackPositionTicks": 6000000000& } })
    scene = launch(rig, { contentId: "film1", mediaType: "movie" })
    plays(t, "movie", scene, "https://jelly.test/Videos/film1/stream.mp4?")
    eq(t, "movie: from the resume point", lastVideo(scene).content.PlayStart, 600)
    ' Play straight away means no library lookup first.
    eq(t, "movie: no detour", rig.sent("/Ancestors").Count(), 0)
    eq(t, "movie: no error", rig.global().toastMessage, {})
end sub

' A link into the running app (roInput), then another over what it plays.
sub testWhileRunning(t as object)
    rig = signedIn()
    hasItem(rig, { "Id": "film1", "Type": "Movie", "Name": "A Film" })
    hasItem(rig, { "Id": "ep2", "Type": "Episode", "Name": "Two", "SeriesId": "show1" })
    scene = launch(rig, invalid)
    eq(t, "running: no player yet", screens(scene, "PlayerScreen").Count(), 0)
    scene.launchArgs = { contentId: "film1", mediaType: "movie" }
    rig.run()
    plays(t, "running", scene, "/Videos/film1/")
    first = lastVideo(scene)
    scene.launchArgs = { contentId: "ep2", mediaType: "episode" }
    rig.run()
    plays(t, "over playback", scene, "/Videos/ep2/")
    eq(t, "over playback: the first stream is stopped and emptied", [first.control, first.content], ["stop", invalid])
end sub

sub testSeriesNextUp(t as object)
    rig = signedIn()
    hasItem(rig, { "Id": "show1", "Type": "Series", "Name": "A Show" })
    ep = { "Id": "ep5", "Type": "Episode", "Name": "Five", "SeriesId": "show1", "ParentIndexNumber": 2, "IndexNumber": 5 }
    hasItem(rig, ep)
    rig.on("GET", "/Shows/NextUp", [{ body: { "Items": [ep] } }])
    scene = launch(rig, { contentId: "show1", mediaType: "series" })
    plays(t, "series", scene, "/Videos/ep5/")
    asked = 0
    for each r in rig.sent("/Shows/NextUp")
        if param(r.url, "SeriesId") = "show1" then asked = asked + 1
    end for
    eq(t, "series: asked for this show", asked > 0, true)
end sub

' Next Up is empty for a show watched to the end: start over.
sub testSeriesFullyWatched(t as object)
    rig = signedIn()
    hasItem(rig, { "Id": "show1", "Type": "Series", "Name": "A Show" })
    ep = { "Id": "ep1", "Type": "Episode", "Name": "One", "SeriesId": "show1", "ParentIndexNumber": 1, "IndexNumber": 1 }
    hasItem(rig, ep)
    rig.on("GET", "/Shows/NextUp", [{ body: { "Items": [] } }])
    ' Two specials, which Jellyfin lists first.
    rig.on("GET", "/Shows/show1/Seasons", [{ body: { "Items": [{ "Id": "extras", "Type": "Season", "IndexNumber": 0 }, { "Id": "season1", "Type": "Season", "IndexNumber": 1 }] } }])
    rig.on("GET", "?ParentId=extras", [{ body: { "Items": [], "TotalRecordCount": 2 } }])
    rig.on("GET", "&StartIndex=2&ParentId=show1", [{ body: { "Items": [ep], "TotalRecordCount": 9 } }])
    scene = launch(rig, { contentId: "show1", mediaType: "series" })
    plays(t, "watched series", scene, "/Videos/ep1/")
end sub

sub testSeriesWithNothing(t as object)
    rig = signedIn()
    hasItem(rig, { "Id": "show1", "Type": "Series", "Name": "A Show" })
    scene = launch(rig, { contentId: "show1", mediaType: "series" })
    failsToHome(t, "series without episodes", scene, rig)
end sub

' The one kind that opens a page instead of playing.
sub testSeason(t as object)
    rig = signedIn()
    hasItem(rig, { "Id": "season2", "Type": "Season", "Name": "Season 2", "SeriesId": "show1" })
    scene = launch(rig, { contentId: "season2", mediaType: "season" })
    detail = screens(scene, "MediaDetailScreen")
    eq(t, "season: its page, no player", [detail.Count(), screens(scene, "PlayerScreen").Count()], [1, 0])
    eq(t, "season: on screen", detail[0].visible, true)
    eq(t, "season: nothing negotiated", rig.sent("/season2/PlaybackInfo").Count(), 0)
end sub

sub testBadLinks(t as object)
    ' Never reaches a request path.
    rig = signedIn()
    scene = launch(rig, { contentId: "../../System/Info?x=", mediaType: "movie" })
    failsToHome(t, "steering id", scene, rig)
    eq(t, "steering id: never sent", rig.sent("System").Count(), 0)

    for each kind in ["movie", "season"]
        rig = signedIn()
        scene = launch(rig, { contentId: "gone", mediaType: kind })
        failsToHome(t, "unknown " + kind, scene, rig)
    end for

    ' Jellyfin answers a made-up all-zeros id with the root folder.
    rig = signedIn()
    hasItem(rig, { "Id": "0000", "Type": "UserRootFolder", "Name": "Media Folders" })
    scene = launch(rig, { contentId: "0000", mediaType: "movie" })
    failsToHome(t, "root folder", scene, rig)
    eq(t, "root folder: nothing negotiated", rig.sent("/0000/PlaybackInfo").Count(), 0)
end sub

' No session yet: the link waits for the sign-in.
sub testAfterSignIn(t as object)
    rig = newRig()
    quiet(rig)
    hasItem(rig, { "Id": "film1", "Type": "Movie", "Name": "A Film" })
    scene = launch(rig, { contentId: "film1", mediaType: "movie" })
    eq(t, "signed out: nothing opened", [screens(scene, "PlayerScreen").Count(), rig.sent("film1").Count()], [0, 0])
    screens(scene, "ServerKindScreen")[0].choice = "jellyfin"
    login = { success: true, serverUrl: "https://jelly.test", accessToken: "tok", userId: "u1", userName: "tester" }
    rig.call(screens(scene, "ServerConnectionScreen")[0], "completeLogin", [login])
    rig.run()
    plays(t, "once signed in", scene, "/Videos/film1/")
end sub

' ---------- Plex ----------

function plexServer(connections as object, uri as string) as object
    rig = newRig()
    quiet(rig)
    entry = { id: "px", kind: "plex", name: "Den", url: "", token: "acct", userId: "p1", userName: "tester", machineId: "m1", accessToken: "ptok", connections: connections, uri: uri }
    rig.store("servers", "list", FormatJson([entry]))
    rig.store("servers", "activeId", "px")
    rig.store("auth", "serverUrl", uri)
    rig.store("auth", "authToken", "ptok")
    rig.store("auth", "serverKind", "plex")
    rig.store("auth", "userId", "p1")
    rig.store("auth", "userName", "tester")
    return rig
end function

function identity(machineId as string, afterMs as integer) as object
    return { body: { "MediaContainer": { "machineIdentifier": machineId } }, afterMs: afterMs }
end function

function plexVideo(id as string, kind as string) as object
    return { "ratingKey": id, "type": kind, "title": "Title " + id, "duration": 6000000, "Media": [{ "container": "mp4"
        "Part": [{ "id": 9, "key": "/library/parts/" + id + "/file.mp4", "Stream": [{ "id": 1, "streamType": 1, "codec": "h264" }, { "id": 2, "streamType": 2, "codec": "aac", "selected": true }] }]
    }] }
end function

sub hasPlex(rig as object, path as string, entries as object)
    rig.on("GET", path, [{ body: { "MediaContainer": { "totalSize": entries.Count(), "Metadata": entries } } }])
end sub

sub plexPlaysFiles(rig as object)
    rig.on("GET", "/transcode/universal/decision", [{ body: { "MediaContainer": { "directPlayDecisionCode": 1000, "generalDecisionCode": 1000 } } }])
end sub

sub testPlexMovie(t as object)
    rig = plexServer([{ uri: "https://home.test", local: true }], "https://home.test")
    rig.on("GET", "home.test/identity", [identity("m1", 5)])
    hasPlex(rig, "/library/metadata/501", [plexVideo("501", "movie")])
    plexPlaysFiles(rig)
    scene = launch(rig, { contentId: "501", mediaType: "movie" })
    plays(t, "Plex movie", scene, "https://home.test/library/parts/501/file.mp4?X-Plex-Token=ptok")
end sub

' A show resolves to an episode through its own On Deck.
sub testPlexSeries(t as object)
    rig = plexServer([{ uri: "https://home.test", local: true }], "https://home.test")
    rig.on("GET", "home.test/identity", [identity("m1", 5)])
    show = { "ratingKey": "600", "type": "show", "title": "A Show", "OnDeck": { "Metadata": [{ "ratingKey": "612", "type": "episode", "title": "Twelve", "parentIndex": 1, "index": 12, "grandparentRatingKey": "600" }] } }
    hasPlex(rig, "/library/metadata/600", [show])
    hasPlex(rig, "/library/metadata/612", [plexVideo("612", "episode")])
    plexPlaysFiles(rig)
    scene = launch(rig, { contentId: "600", mediaType: "series" })
    plays(t, "Plex series", scene, "/library/parts/612/file.mp4")

    ' Never started: its first regular episode, not the special Plex lists first.
    rig = plexServer([{ uri: "https://home.test", local: true }], "https://home.test")
    rig.on("GET", "home.test/identity", [identity("m1", 5)])
    hasPlex(rig, "/library/metadata/600", [{ "ratingKey": "600", "type": "show", "title": "A Show" }])
    hasPlex(rig, "/library/metadata/600/children", [
        { "ratingKey": "601", "type": "season", "index": 0, "leafCount": 3, "viewedLeafCount": 0 }
        { "ratingKey": "602", "type": "season", "index": 1, "leafCount": 8, "viewedLeafCount": 0 }
    ])
    hasPlex(rig, "/library/metadata/600/allLeaves", [{ "ratingKey": "620", "type": "episode", "title": "One", "parentIndex": 1, "index": 1, "grandparentRatingKey": "600" }])
    hasPlex(rig, "/library/metadata/620", [plexVideo("620", "episode")])
    plexPlaysFiles(rig)
    scene = launch(rig, { contentId: "600", mediaType: "series" })
    plays(t, "Plex series, never started", scene, "/library/parts/620/file.mp4")
    eq(t, "Plex series, never started: past the specials", param(rig.sent("/allLeaves")[0].url, "X-Plex-Container-Start"), "3")
end sub

' Every address is asked at once; the best that is this server wins, and the
' link then plays from it.
sub testPlexAddressRace(t as object)
    home = "https://home.test"
    away = "https://away.test"
    relay = "https://relay.test"
    all = [{ uri: relay, relay: true }, { uri: away }, { uri: home, local: true }]
    never = { never: true }
    cases = [
        { name: "the first direct one to answer", saved: home, home: identity("m1", 20), away: identity("m1", 5), relay: identity("m1", 5), pick: away }
        { name: "home is dead", saved: home, home: never, away: identity("m1", 400), relay: identity("m1", 5), pick: away }
        { name: "only the relay", saved: home, home: { code: -7 }, away: { code: 502 }, relay: identity("m1", 5), pick: relay }
        { name: "a relay waits for the direct ones", saved: home, home: never, away: never, relay: identity("m1", 5), pick: relay }
        { name: "another server on that address", saved: home, home: identity("other", 5), away: identity("m1", 900), relay: never, pick: away }
        { name: "a direct one past the 6 s", saved: home, home: never, away: identity("m1", 7000), relay: identity("m1", 5), pick: relay }
    ]
    for each c in cases
        rig = plexServer(all, c.saved)
        rig.on("GET", "home.test/identity", [c.home])
        rig.on("GET", "away.test/identity", [c.away])
        rig.on("GET", "relay.test/identity", [c.relay])
        hasPlex(rig, "/library/metadata/501", [plexVideo("501", "movie")])
        plexPlaysFiles(rig)
        scene = launch(rig, { contentId: "501", mediaType: "movie" })
        eq(t, "address, " + c.name + ": all asked, no token", [rig.sent("/identity").Count(), rig.sent("/identity")[0].headers["X-Plex-Token"]], [3, invalid])
        eq(t, "address, " + c.name, rig.global().serverUrl, c.pick)
        eq(t, "address, " + c.name + ": remembered", rig.stored("auth", "serverUrl"), c.pick)
        plays(t, "address, " + c.name, scene, c.pick + "/library/parts/501/")
    end for
end sub

' Nothing answers: Home opens on the saved address and says so; the link
' fails like any other that can't be read.
sub testPlexNoAddress(t as object)
    rig = plexServer([{ uri: "https://home.test", local: true }], "https://home.test")
    rig.on("GET", "home.test/", [{ never: true }])
    scene = launch(rig, { contentId: "501", mediaType: "movie" })
    eq(t, "no address: flagged", rig.global().plexUnreachable, true)
    eq(t, "no address: the saved one kept", rig.global().serverUrl, "https://home.test")
    failsToHome(t, "no address", scene, rig)
end sub
