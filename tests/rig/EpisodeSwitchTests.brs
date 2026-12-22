' Previous / Next Episode and the Episodes menu, by remote key, through
' PlayerScreen and its own JellyfinApi task, on Jellyfin and on Plex.

sub main()
    t = { passed: 0, failed: 0 }
    testNext(t)
    testPrevious(t)
    testOnlyWhereItLeads(t)
    testNotAnEpisode(t)
    testDoublePress(t)
    testTracksCarry(t)
    testBeforeItPlays(t)
    testLeftAtOnce(t)
    testFailures(t)
    testStaleLookup(t)
    testEndsMeanwhile(t)
    testPressedAfterTheEnd(t)
    testPickWhileLoading(t)
    testPickBeforeResumeShows(t)
    testLookupBlocksNothing(t)
    testLookupRetries(t)
    testPastTheSeasonsEnd(t)
    testSeriesEnd(t)
    testLongPlexSeason(t)
    testMenu(t)
    testLongSeason(t)
    testMenuHoldsControls(t)
    testSeekKeys(t)
    testPlexNext(t)
    finish(t)
end sub

' Season 1: a1, a2. Season 2: b1, b2, b3 (missing), b4. b4 was left at 300 s.
function jellyfin() as object
    rig = newRig()
    rig.global().addFields({
        serverUrl: "https://jelly.test", serverKind: "jellyfin", authToken: "tok", userId: "u1", deviceId: "dev1"
        measuredBitrate: 0, probedBitrate: 0, toastMessage: {}, launchMilestone: "", sessionSubtitleTitle: "", sessionViewMode: ""
        watchStateVersion: 0, reminderShowing: false
    })
    rig.on("GET", "", [{ code: 404 }])
    rig.on("POST", "/Sessions/Playing", [{ code: 204 }])
    rig.on("DELETE", "/Videos/ActiveEncodings", [{ code: 204 }])
    rig.on("POST", "/PlaybackInfo", [stream("s1"), stream("s2"), stream("s3"), stream("s4")])
    rig.on("GET", "/Shows/show/Seasons", [{ body: { "Items": [season("sp", 0), season("one", 1), season("two", 2)] } }])
    rig.on("GET", "SeasonId=one", [{ body: { "Items": [ep("a1", 1, 1), ep("a2", 1, 2)] } }])
    b3 = ep("b3", 2, 3)
    b3["LocationType"] = "Virtual"
    rig.on("GET", "SeasonId=two", [{ body: { "Items": [ep("b1", 2, 1), ep("b2", 2, 2), b3, ep("b4", 2, 4)] } }])
    for each e in [ep("a1", 1, 1), ep("a2", 1, 2), ep("b1", 2, 1), ep("b2", 2, 2), ep("b4", 2, 4)]
        secs = 0
        if e["Id"] = "b4" then secs = 300
        e["UserData"] = { "PlaybackPositionTicks": secs * 10000000& }
        rig.on("GET", "/Items/" + e["Id"] + "?", [{ body: e }])
    end for
    return rig
end function

function season(id as string, n as integer) as object
    return { "Id": id, "Type": "Season", "IndexNumber": n }
end function

function ep(id as string, s as integer, n as integer) as object
    seasonIds = ["sp", "one", "two"]
    return { "Id": id, "Type": "Episode", "Name": "Part " + id, "SeriesId": "show", "SeriesName": "Show", "SeasonId": seasonIds[s], "ParentIndexNumber": s, "IndexNumber": n }
end function

' A remux over HLS, so there is an encode to end.
function stream(session as string) as object
    return { body: { "PlaySessionId": session, "MediaSources": [{
        "Id": "file", "Container": "mkv", "Bitrate": 10000000, "RunTimeTicks": 12000000000&, "DefaultAudioStreamIndex": 1
        "TranscodingUrl": "/videos/x/master.m3u8?PlaySessionId=" + session + "&TranscodeReasons=ContainerNotSupported"
        "MediaStreams": [
            { "Type": "Video", "Index": 0, "Codec": "h264", "Width": 1920, "Height": 1080, "BitRate": 9000000, "VideoRangeType": "SDR" }
            { "Type": "Audio", "Index": 1, "Codec": "aac", "Language": "eng", "DisplayTitle": "English" }
            { "Type": "Audio", "Index": 2, "Codec": "aac", "Language": "fra", "DisplayTitle": "French" }
            { "Type": "Subtitle", "Index": 3, "Language": "eng", "DisplayTitle": "English subs" }
        ]
    }] } }
end function

function open(rig as object, item as object) as object
    player = CreateObject("roSGNode", "PlayerScreen")
    player.itemData = item
    rig.run()
    return player
end function

sub playing(rig as object, player as object, secs as integer)
    v = player.findNode("video")
    v.state = "playing"
    v.position = secs
    rig.run()
end sub

' The row's buttons left to right, by their names (each named when it has the
' highlight). Leaves the highlight on the last.
function row(rig as object, player as object) as object
    rig.press(player, "up")
    for i = 1 to 12
        rig.press(player, "left")
    end for
    out = []
    for i = 1 to 12
        name = highlighted(player)
        if out.Count() > 0 and out[out.Count() - 1] = name then exit for
        out.push(name)
        rig.press(player, "right")
    end for
    return out
end function

function highlighted(player as object) as string
    buttons = player.findNode("osdBtnRow")
    return buttons.getChild(buttons.getChildCount() - 1).text
end function

' Up to the buttons, along to the named one, OK.
sub pressButton(t as object, rig as object, player as object, button as string)
    if row(rig, player).Count() = 0 then return
    for i = 1 to 12
        if highlighted(player) = button
            rig.press(player, "OK")
            return
        end if
        rig.press(player, "left")
    end for
    eq(t, button + " is in the row", false, true)
end sub

' The Episodes menu's rows on screen; ">" the highlighted one, "*" the current.
function menuRows(player as object) as object
    out = []
    rows = player.findNode("osdMenuRows")
    for j = 0 to rows.getChildCount() - 1
        cell = rows.getChild(j)
        line = cell.getChild(1).text
        if cell.getChild(1).color = "#000000" then line = ">" + line
        if cell.getChildCount() > 2 then line = line + "*"
        out.push(line)
    end for
    return out
end function

function ticksOf(req as object) as dynamic
    return ParseJson(req.body).PositionTicks
end function

sub nearAnswers(player as object, id as string, near as object)
    player.findNode("nearTask").response = { success: true, action: "getSiblingEpisodes", context: id, near: near }
end sub

sub testNext(t as object)
    rig = jellyfin()
    player = open(rig, ep("b2", 2, 2))
    playing(rig, player, 100)
    rig.forget()
    pressButton(t, rig, player, "Next Episode")
    v = player.findNode("video")
    eq(t, "next: plays on until the answer", v.control, "play")
    rig.run()

    ' b3 is missing.
    all = rig.sent("")
    stops = []
    ended = -1
    asked = -1
    for i = 0 to all.Count() - 1
        if Instr(1, all[i].url, "/Sessions/Playing/Stopped") > 0 then stops.push(all[i])
        if Instr(1, all[i].url, "/ActiveEncodings") > 0 then ended = i
        if Instr(1, all[i].url, "/PlaybackInfo") > 0 then asked = i
    end for
    eq(t, "next: one stop, for the old episode, where it was", [stops.Count(), ParseJson(stops[0].body).ItemId, ticksOf(stops[0])], [1, "b2", 1000000000])
    eq(t, "next: nothing marked watched", [rig.sent("/PlayedItems").Count(), rig.sent("/UserPlayedItems").Count()], [0, 0])
    eq(t, "next: the encode ended before the new stream was asked for", [ended >= 0 and ended < asked, param(all[ended].url, "playSessionId")], [true, "s1"])
    has(t, "next: the one after the missing one", all[asked].url, "/Items/b4/PlaybackInfo")
    eq(t, "next: from where it was left", [param(v.content.url, "PlaySessionId"), v.content.PlayStart, v.control], ["s2", 300, "play"])
    eq(t, "next: its title", player.findNode("osdTitle").text, "S2:E4 · Part b4")

    ' Its own reports go on from there.
    playing(rig, player, 305)
    starts = rig.sent("/Sessions/Playing")
    eq(t, "next: the new one reported started", ParseJson(starts[starts.Count() - 1].body).ItemId, "b4")
end sub

sub testPrevious(t as object)
    rig = jellyfin()
    player = open(rig, ep("b1", 2, 1))
    playing(rig, player, 50)
    pressButton(t, rig, player, "Previous Episode")
    rig.run()
    has(t, "previous: over the season's start", player.findNode("osdTitle").text, "S1:E2")
    eq(t, "previous: never started, so from the beginning", player.findNode("video").content.PlayStart, 0)
    eq(t, "previous: the row follows", row(rig, player)[0], "Previous Episode")
end sub

sub testOnlyWhereItLeads(t as object)
    rig = jellyfin()
    player = open(rig, ep("b2", 2, 2))
    eq(t, "row: in order", row(rig, player), ["Previous Episode", "Pause", "Next Episode", "Start Over", "Episodes", "Subtitles", "Audio", "Quality", "View Mode"])

    rig = jellyfin()
    player = open(rig, ep("a1", 1, 1))
    eq(t, "row: first episode", row(rig, player), ["Pause", "Next Episode", "Start Over", "Episodes", "Subtitles", "Audio", "Quality", "View Mode"])

    rig = jellyfin()
    player = open(rig, ep("b4", 2, 4))
    eq(t, "row: last episode", row(rig, player), ["Previous Episode", "Pause", "Start Over", "Episodes", "Subtitles", "Audio", "Quality", "View Mode"])

    ' The highlight stays on Pause though Previous arrives before it.
    rig = jellyfin()
    player = open(rig, ep("b2", 2, 2))
    rig.press(player, "up")
    eq(t, "row: opens on Pause", highlighted(player), "Pause")
end sub

sub testNotAnEpisode(t as object)
    plain = ["Pause", "Start Over", "Subtitles", "Audio", "Quality", "View Mode"]
    for each kind in ["Movie", "Trailer", "Video"]
        rig = jellyfin()
        player = open(rig, { "Id": "film", "Type": kind, "Name": "A Film" })
        eq(t, kind + ": today's row", row(rig, player), plain)
        eq(t, kind + ": nothing looked up", rig.sent("/Shows/").Count(), 0)
    end for

    ' A channel's programme is an episode, but not one that was picked.
    rig = jellyfin()
    player = CreateObject("roSGNode", "PlayerScreen")
    player.channelContext = { channelId: "c1", startPositionSeconds: 10 }
    player.itemData = ep("b2", 2, 2)
    rig.run()
    eq(t, "channel: nothing looked up", rig.sent("/Shows/").Count(), 0)
end sub

sub testDoublePress(t as object)
    rig = jellyfin()
    player = open(rig, ep("a1", 1, 1))
    playing(rig, player, 20)
    pressButton(t, rig, player, "Next Episode")
    rig.press(player, "OK")
    rig.run()
    has(t, "double press: one episode on", player.findNode("osdTitle").text, "S1:E2")
    eq(t, "double press: one new stream", rig.sent("/PlaybackInfo").Count(), 2)
    eq(t, "double press: asked for once", rig.sent("/Items/a2?").Count(), 1)
    eq(t, "double press: still on Next", highlighted(player), "Next Episode")

    ' Nor does one while the new episode's stream is being asked for.
    rig = jellyfin()
    player = open(rig, ep("b1", 2, 1))
    playing(rig, player, 20)
    pressButton(t, rig, player, "Next Episode")
    rig.call(player, "onSwitchItem", [{ success: true, item: ep("b2", 2, 2) }])
    rig.press(player, "OK")
    rig.run()
    has(t, "press while loading: one episode on", player.findNode("osdTitle").text, "S2:E2")
end sub

sub testTracksCarry(t as object)
    rig = jellyfin()
    player = open(rig, ep("b1", 2, 1))
    playing(rig, player, 20)
    pressButton(t, rig, player, "Audio")
    rig.press(player, "down")
    rig.press(player, "OK")
    rig.run()
    playing(rig, player, 25)
    pressButton(t, rig, player, "Subtitles")
    rig.press(player, "down")
    rig.press(player, "OK")
    rig.run()
    playing(rig, player, 30)
    rig.on("POST", "/PlaybackInfo", [stream("s8"), stream("s9")])
    pressButton(t, rig, player, "Next Episode")
    rig.run()
    asked = rig.sent("/PlaybackInfo")
    last = asked[asked.Count() - 1].url
    has(t, "tracks: for the next episode", last, "/Items/b2/")
    eq(t, "tracks: French, with subtitles", [param(last, "AudioStreamIndex"), param(last, "SubtitleStreamIndex")], ["2", "3"])
end sub

' Left before it ever played: there is no place to report.
sub testBeforeItPlays(t as object)
    rig = jellyfin()
    player = open(rig, ep("b4", 2, 4))
    pressButton(t, rig, player, "Previous Episode")
    rig.run()
    eq(t, "not started: no stop at 0", rig.sent("/Sessions/Playing/Stopped").Count(), 0)
    eq(t, "not started: its encode ended", param(rig.sent("/ActiveEncodings")[0].url, "playSessionId"), "s1")
    has(t, "not started: moved", player.findNode("osdTitle").text, "S2:E2")
end sub

' Passed through before the resumed stream has said where it is.
sub testLeftAtOnce(t as object)
    rig = jellyfin()
    player = open(rig, ep("b2", 2, 2))
    playing(rig, player, 100)
    pressButton(t, rig, player, "Next Episode")
    rig.run()
    v = player.findNode("video")
    v.state = "playing"
    v.position = 0
    rig.run()
    rig.forget()
    pressButton(t, rig, player, "Previous Episode")
    rig.run()
    report = rig.sent("/Sessions/Playing/Stopped")[0]
    eq(t, "left at once: keeps its place", [ParseJson(report.body).ItemId, ticksOf(report)], ["b4", 3000000000&])
end sub

sub testFailures(t as object)
    ' The new episode can't be read: the old one plays on, untouched.
    rig = jellyfin()
    rig.on("GET", "/Items/b4?", [{ code: 500 }, { body: ep("b4", 2, 4) }])
    player = open(rig, ep("b2", 2, 2))
    playing(rig, player, 100)
    pressButton(t, rig, player, "Next Episode")
    rig.run()
    eq(t, "failed: still playing", [player.findNode("video").control, rig.sent("/PlaybackInfo").Count(), rig.sent("/Stopped").Count()], ["play", 1, 0])
    eq(t, "failed: said so", rig.global().toastMessage.message, "Could not load item.")
    rig.press(player, "OK")
    rig.run()
    has(t, "failed: a second press works", player.findNode("osdTitle").text, "S2:E4")

    ' The lookup failed: tried again when the controls open.
    rig = jellyfin()
    rig.on("GET", "SeasonId=two", [{ code: 500 }, { body: { "Items": [ep("b1", 2, 1), ep("b2", 2, 2), ep("b4", 2, 4)] } }])
    player = open(rig, ep("b2", 2, 2))
    rig.press(player, "up")
    rig.run()
    eq(t, "lookup: asked again", row(rig, player)[0], "Previous Episode")
end sub

' An answer about the episode before the switch is not this one's.
sub testStaleLookup(t as object)
    rig = jellyfin()
    player = open(rig, ep("b2", 2, 2))
    nearAnswers(player, "a1", { ok: true, season: [], previousId: "", nextId: "" })
    eq(t, "stale: ignored", row(rig, player)[0], "Previous Episode")
end sub

' Ended by itself while the next was loading: the Up Next screen has it.
sub testEndsMeanwhile(t as object)
    rig = jellyfin()
    rig.on("GET", "StartItemId=b2", [{ body: { "Items": [ep("b2", 2, 2), ep("b4", 2, 4)] } }])
    player = open(rig, ep("b2", 2, 2))
    playing(rig, player, 1195)
    pressButton(t, rig, player, "Previous Episode")
    player.findNode("video").state = "finished"
    rig.run()
    eq(t, "ended: Up Next, and no jump back", [player.findNode("nextUp").visible, rig.sent("/PlaybackInfo").Count()], [true, 1])
    eq(t, "ended: that one is watched", rig.sent("PlayedItems/b2").Count(), 1)
end sub

' Pressed once the episode has ended, while Up Next is looked up: Up Next's.
sub testPressedAfterTheEnd(t as object)
    rig = jellyfin()
    rig.on("GET", "StartItemId=b2", [{ body: { "Items": [ep("b2", 2, 2), ep("b4", 2, 4)] } }])
    player = open(rig, ep("b2", 2, 2))
    playing(rig, player, 1195)
    player.findNode("video").state = "finished"
    pressButton(t, rig, player, "Previous Episode")
    rig.run()
    eq(t, "after the end: Up Next alone", [player.findNode("nextUp").visible, player.findNode("osdTitle").text, rig.sent("/PlaybackInfo").Count()], [true, "S2:E2 · Part b2", 1])

    ' Nor does a caption change start the finished video again under it.
    rig.call(player, "applyCaptionsMode", ["On"])
    rig.run()
    eq(t, "Up Next: nothing starts under it", rig.sent("/PlaybackInfo").Count(), 1)
end sub

' A pick made while the new episode loads: the node still reads the old one's.
sub testPickWhileLoading(t as object)
    rig = jellyfin()
    player = open(rig, ep("b2", 2, 2))
    playing(rig, player, 700)
    pressButton(t, rig, player, "Next Episode")
    rig.run()
    v = player.findNode("video")
    v.position = 700
    pressButton(t, rig, player, "Audio")
    rig.press(player, "down")
    rig.press(player, "OK")
    rig.run()
    eq(t, "pick while loading: the new one's place", [player.findNode("osdTitle").text, v.content.PlayStart], ["S2:E4 · Part b4", 300])

    ' One with no place of its own starts at the beginning.
    rig = jellyfin()
    player = open(rig, ep("b1", 2, 1))
    playing(rig, player, 700)
    pressButton(t, rig, player, "Next Episode")
    rig.run()
    player.findNode("video").position = 700
    rig.call(player, "restartStream", [""])
    rig.run()
    eq(t, "pick while loading: from the start", player.findNode("video").content.PlayStart, 0)
end sub

' A resumed video, before the node has said where it is and just after.
sub testPickBeforeResumeShows(t as object)
    for each state in ["buffering", "playing"]
        rig = jellyfin()
        item = ep("b4", 2, 4)
        item["UserData"] = { "PlaybackPositionTicks": 3000000000& }
        player = CreateObject("roSGNode", "PlayerScreen")
        player.playAction = "resume"
        player.itemData = item
        rig.run()
        v = player.findNode("video")
        v.state = state
        v.position = 0
        rig.run()
        rig.call(player, "restartStream", [""])
        rig.run()
        eq(t, "resumed, " + state + ": a pick keeps the place", v.content.PlayStart, 300)
        ' And a second one before that stream plays.
        rig.call(player, "restartStream", [""])
        rig.call(player, "restartStream", [""])
        rig.run()
        eq(t, "resumed, " + state + ": so does a double pick", v.content.PlayStart, 300)
    end for
end sub

' The lookup under way: a report goes to the server's task at once.
sub testLookupBlocksNothing(t as object)
    rig = jellyfin()
    rig.on("GET", "SeasonId=two", [{ code: 500 }])
    player = open(rig, ep("b2", 2, 2))
    rig.press(player, "up")
    player.findNode("video").state = "playing"
    eq(t, "lookup: the start report does not wait for it", player.findNode("apiTask").request.action, "reportStart")

    ' A server that never answers it is given up on soon.
    rig = jellyfin()
    rig.on("GET", "SeasonId=two", [{ never: true }])
    clock = CreateObject("roTimespan")
    player = open(rig, ep("b2", 2, 2))
    eq(t, "lookup: a short wait", clock.TotalSeconds() < 10, true)
end sub

sub testLookupRetries(t as object)
    rig = jellyfin()
    rig.on("GET", "SeasonId=two", [{ code: 500 }])
    player = open(rig, ep("b2", 2, 2))
    for i = 1 to 5
        rig.press(player, "right")
        rig.run()
    end for
    eq(t, "lookup: tried once more, then left", rig.sent("SeasonId=two").Count(), 2)
end sub

' Next pressed again and again over a season's end never lands on Pause.
sub testPastTheSeasonsEnd(t as object)
    rig = jellyfin()
    player = open(rig, ep("a1", 1, 1))
    playing(rig, player, 20)
    pressButton(t, rig, player, "Next Episode")
    v = player.findNode("video")
    rig.call(player, "onSwitchItem", [{ success: true, item: ep("a2", 1, 2) }])
    eq(t, "season's end: Next stays while it is looked up", highlighted(player), "Next Episode")
    rig.press(player, "OK")
    eq(t, "season's end: and does nothing yet", v.control, "stop")
    rig.run()
    playing(rig, player, 5)
    rig.press(player, "OK")
    rig.call(player, "onSwitchItem", [{ success: true, item: ep("b1", 2, 1) }])
    eq(t, "next season: the row stays whole", highlighted(player), "Next Episode")
    rig.press(player, "OK")
    eq(t, "next season: nothing paused", v.control, "stop")
    rig.run()
    eq(t, "next season: there", [player.findNode("osdTitle").text, highlighted(player), v.control], ["S2:E1 · Part b1", "Next Episode", "play"])
end sub

' At the last episode Next goes for good; a press already on its way to it
' doesn't pause, a later one on Pause does.
sub testSeriesEnd(t as object)
    rig = jellyfin()
    player = open(rig, ep("b2", 2, 2))
    playing(rig, player, 20)
    pressButton(t, rig, player, "Next Episode")
    rig.run()
    v = player.findNode("video")
    eq(t, "series' end: on Pause", highlighted(player), "Pause")
    v.state = "playing"
    rig.press(player, "OK")
    eq(t, "series' end: a late press is not a pause", v.control, "play")
    rig.press(player, "right")
    rig.press(player, "left")
    rig.press(player, "OK")
    eq(t, "series' end: a meant one is", v.control, "pause")

    ' With the controls hidden there was no press on its way.
    rig = jellyfin()
    player = open(rig, ep("b2", 2, 2))
    playing(rig, player, 20)
    pressButton(t, rig, player, "Next Episode")
    rig.press(player, "back")
    rig.run()
    v = player.findNode("video")
    v.state = "playing"
    rig.press(player, "up")
    eq(t, "controls hidden: back on Pause", highlighted(player), "Pause")
    rig.press(player, "OK")
    eq(t, "controls hidden: Pause pauses", v.control, "pause")

    ' Nor once they were left and opened again.
    rig = jellyfin()
    player = open(rig, ep("b2", 2, 2))
    playing(rig, player, 20)
    pressButton(t, rig, player, "Next Episode")
    rig.run()
    v = player.findNode("video")
    v.state = "playing"
    player.findNode("osdTimer").fire = true
    rig.press(player, "up")
    rig.press(player, "OK")
    eq(t, "controls opened again: Pause pauses", v.control, "pause")
end sub

sub testMenu(t as object)
    rig = jellyfin()
    player = open(rig, ep("b2", 2, 2))
    playing(rig, player, 100)
    pressButton(t, rig, player, "Episodes")
    lit = []
    for each cell in player.findNode("osdBtnRow").getChildren(-1, 0)
        if cell.subtype() = "Group" and cell.getChild(0).width = 80 then lit.push(cell.getChild(1).uri)
    end for
    eq(t, "menu: its button stays lit", lit, ["pkg:/images/osd_ic_episodes.png"])
    eq(t, "menu: title", player.findNode("osdMenuTitle").text, "Season 2")
    eq(t, "menu: on the current one, marked, none missing", menuRows(player), ["1. Part b1", ">2. Part b2*", "4. Part b4"])

    ' Back closes only the menu.
    rig.press(player, "back")
    eq(t, "menu: back", [player.findNode("osdMenu").visible, player.done, highlighted(player)], [false, false, "Episodes"])

    ' The one playing just closes it.
    rig.press(player, "OK")
    rig.press(player, "OK")
    rig.run()
    eq(t, "menu: the same one", [player.findNode("osdMenu").visible, rig.sent("/PlaybackInfo").Count()], [false, 1])

    rig.press(player, "OK")
    rig.press(player, "down")
    rig.press(player, "OK")
    rig.run()
    eq(t, "menu: another", [player.findNode("osdMenu").visible, player.findNode("osdTitle").text, player.findNode("video").content.PlayStart], [false, "S2:E4 · Part b4", 300])
    eq(t, "menu: the old one's place", ticksOf(rig.sent("/Sessions/Playing/Stopped")[0]), 1000000000)
end sub

sub testLongSeason(t as object)
    rig = jellyfin()
    many = []
    for i = 1 to 150
        many.push(ep("m" + i.toStr(), 2, i))
    end for
    rig.on("GET", "SeasonId=two", [{ body: { "Items": many } }])
    player = open(rig, ep("m100", 2, 100))
    pressButton(t, rig, player, "Episodes")
    rows = menuRows(player)
    eq(t, "long: eight rows, the current one among them", [rows.Count(), rows[0], rows[3]], [8, "97. Part m97", ">100. Part m100*"])
    for i = 1 to 60
        rig.press(player, "down")
    end for
    rows = menuRows(player)
    eq(t, "long: to the end", [rows.Count(), rows[7]], [8, ">150. Part m150"])
end sub

sub testMenuHoldsControls(t as object)
    rig = jellyfin()
    player = open(rig, ep("b2", 2, 2))
    playing(rig, player, 100)
    pressButton(t, rig, player, "Episodes")
    player.findNode("osdTimer").fire = true
    eq(t, "controls: stay with the menu open", [player.findNode("osdMenu").visible, player.findNode("osdTimer").control], [true, "start"])
    ' The season is read again behind it.
    nearAnswers(player, "b2", { ok: true, season: [{ Id: "b2", Name: "Part b2", IndexNumber: 2 }], previousId: "", nextId: "" })
    rig.press(player, "down")
    rig.press(player, "OK")
    rig.run()
    has(t, "controls: a row is the episode it showed", player.findNode("osdTitle").text, "S2:E4")
end sub

sub testSeekKeys(t as object)
    for each pair in [["fastforward", 110], ["rewind", 90], ["replay", 90]]
        rig = jellyfin()
        player = open(rig, ep("b2", 2, 2))
        playing(rig, player, 100)
        rig.press(player, pair[0])
        player.findNode("seekTimer").fire = true
        rig.run()
        eq(t, pair[0] + ": still seeks", [player.findNode("video").seek, rig.sent("/PlaybackInfo").Count()], [pair[1], 1])
    end for
end sub

' ---------- Plex ----------

function plexEp(id as string, s as integer, n as integer, offsetMs = 0 as integer) as object
    return { "ratingKey": id, "type": "episode", "title": "Part " + id, "index": n, "parentIndex": s, "grandparentRatingKey": "10"
        "parentRatingKey": "2" + s.toStr(), "duration": 1200000, "viewOffset": offsetMs, "Media": [{
            "id": 1, "container": "mkv", "bitrate": 9000, "duration": 1200000, "width": 1920, "height": 1080, "Part": [{
                "id": 2, "key": "/library/parts/2/file.mkv", "Stream": [
                    { "id": 3, "streamType": 1, "index": 0, "codec": "h264", "width": 1920, "height": 1080 }
                    { "id": 4, "streamType": 2, "index": 1, "codec": "aac", "languageCode": "eng", "displayTitle": "English", "selected": true }
                ]
            }]
        }] }
end function

function plexList(items as object) as object
    return [{ body: { "MediaContainer": { "Metadata": items } } }]
end function

sub testPlexNext(t as object)
    rig = newRig()
    rig.global().addFields({
        serverUrl: "https://plex.test", serverKind: "plex", authToken: "ptok", userId: "p1", deviceId: "dev1", plexUnreachable: false
        measuredBitrate: 0, probedBitrate: 0, toastMessage: {}, launchMilestone: "", sessionSubtitleTitle: "", sessionViewMode: ""
        watchStateVersion: 0, reminderShowing: false
    })
    rig.store("seerr", "plexClientId", "client1")
    rig.on("GET", "", [{ code: 404 }])
    rig.on("GET", "/:/timeline", [{}])
    rig.on("GET", "/transcode/universal/stop", [{}])
    rig.on("GET", "/decision", [{ body: { "MediaContainer": { "directPlayDecisionCode": 3000, "generalDecisionCode": 1001, "transcodeDecisionCode": 1001
        "Metadata": [{ "Media": [{ "bitrate": 9000, "width": 1920, "height": 1080, "videoCodec": "h264", "Part": [{ "Stream": [
            { "id": 3, "streamType": 1, "decision": "copy" }, { "id": 4, "streamType": 2, "decision": "copy" }
        ] }] }] }] } } }])
    rig.on("GET", "/library/metadata/10/children", plexList([
        { "ratingKey": "21", "type": "season", "index": 1 }, { "ratingKey": "22", "type": "season", "index": 2 }
    ]))
    rig.on("GET", "/library/metadata/21/children", plexList([plexEp("101", 1, 1), plexEp("102", 1, 2)]))
    rig.on("GET", "/library/metadata/22/children", plexList([plexEp("201", 2, 1), plexEp("202", 2, 2)]))
    rig.on("GET", "/library/metadata/102", plexList([plexEp("102", 1, 2)]))
    rig.on("GET", "/library/metadata/201", plexList([plexEp("201", 2, 1, 300000)]))
    item = { "Id": "102", "Type": "Episode", "Name": "Part 102", "SeriesId": "10", "SeasonId": "21", "ParentIndexNumber": 1, "IndexNumber": 2 }
    player = open(rig, item)
    playing(rig, player, 100)
    rig.forget()
    pressButton(t, rig, player, "Next Episode")
    rig.run()
    v = player.findNode("video")
    has(t, "plex: over the finale", player.findNode("osdTitle").text, "S2:E1")
    eq(t, "plex: from where it was left", v.content.PlayStart, 300)
    stopped = []
    for each r in rig.sent("/:/timeline")
        if param(r.url, "state") = "stopped" then stopped.push([param(r.url, "ratingKey"), param(r.url, "time")])
    end for
    eq(t, "plex: the old one's place, once", stopped, [["102", "100000"]])
    eq(t, "plex: not scrobbled", rig.sent("/:/scrobble").Count(), 0)
    pressButton(t, rig, player, "Episodes")
    eq(t, "plex: its season", menuRows(player), [">1. Part 201*", "2. Part 202"])
end sub

' Plex can't say where an episode is in its season: found by halving.
sub testLongPlexSeason(t as object)
    rig = newRig()
    rig.global().addFields({ serverUrl: "https://plex.test", serverKind: "plex", authToken: "ptok", userId: "p1", deviceId: "dev1", plexUnreachable: false })
    rig.store("seerr", "plexClientId", "client1")
    rig.on("GET", "", [{ code: 404 }])
    rig.on("GET", "/library/metadata/21/children?", [{ body: { "MediaContainer": { "totalSize": 1024, "Metadata": [plexEp("p1", 1, 1)] } } }])
    for i = 0 to 1023
        n = (i + 1).toStr()
        rig.on("GET", "X-Plex-Container-Size=1&X-Plex-Container-Start=" + i.toStr(), [{ body: { "MediaContainer": { "totalSize": 1024, "Metadata": [{ "ratingKey": "p" + n, "type": "episode", "index": i + 1, "parentIndex": 1 }] } } }])
    end for
    rig.on("GET", "X-Plex-Container-Size=500&X-Plex-Container-Start=524", [{ body: { "MediaContainer": { "totalSize": 1024
        "Metadata": [plexEp("p899", 1, 899), plexEp("p900", 1, 900), plexEp("p901", 1, 901)] } } }])
    r = ask(t, rig, { action: "getSiblingEpisodes", context: "p900", seriesId: "10", current: { Id: "p900", SeasonId: "21", ParentIndexNumber: 1, IndexNumber: 900 } })
    eq(t, "plex, long season: its neighbours", [r.near.ok, r.near.previousId, r.near.nextId], [true, "p899", "p901"])
    eq(t, "plex, long season: no more than a dozen reads", rig.sent("/children").Count() <= 12, true)
end sub
