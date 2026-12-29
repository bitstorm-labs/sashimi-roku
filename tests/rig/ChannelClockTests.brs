' Channels on a device whose clock is not the server's (#410): the guide, the
' break card, the station banner and reminders, through the real screens and
' the JellyfinApi task. `skew` is how far the server is ahead of this device.

sub main()
    t = { passed: 0, failed: 0 }
    for each skew in [120, -120, 0]
        testGuideTunes(t, skew)
        testGuideLater(t, skew)
        testBreakAfterHome(t, skew)
        testBanner(t, skew)
    end for
    testFirstBreak(t, 120)
    testFirstBreak(t, -120)
    testFirstBreakUnknown(t)
    testReminder(t, 420)
    testReminder(t, -420)
    testReminder(t, 0)
    testReminderKept(t)
    testReminderGuideFails(t)
    testOtherServer(t)
    testClockChange(t)
    finish(t)
end sub

function channelServer() as object
    rig = newRig()
    rig.global().addFields({
        serverUrl: "https://jelly.test", serverKind: "jellyfin", authToken: "tok", userId: "u1", deviceId: "dev1"
        measuredBitrate: 0, probedBitrate: 0, toastMessage: {}, launchMilestone: "", sessionSubtitleTitle: "", sessionViewMode: ""
        watchStateVersion: 0, reminderShowing: false, channelsRefresh: 0, isAdministrator: false, serverClock: {}
    })
    rig.on("GET", "", [{ code: 404 }])
    rig.on("GET", "/Users/u1/Items/now", [{ body: { "Id": "now", "Type": "Movie", "Name": "Lighthouse", "RunTimeTicks": 72000000000& } }])
    rig.on("POST", "/PlaybackInfo", [{ body: { "PlaySessionId": "s1", "MediaSources": [{ "Id": "now", "Container": "mp4", "MediaStreams": [{ "Type": "Video", "Index": 0, "Codec": "h264" }] }] } }])
    return rig
end function

function deviceTime() as integer
    return CreateObject("roDateTime").AsSeconds()
end function

function iso(epoch as integer) as string
    dt = CreateObject("roDateTime")
    dt.FromSeconds(epoch)
    return Left(dt.ToISOString(), 19) + ".0000000Z"
end function

' The guide made at `server`: Lighthouse on for ten minutes with `left`
' seconds to go, then Harbour.
sub guideAt(rig as object, server as integer, left as integer, joinSeconds = 600 as integer)
    rig.on("GET", "/VirtualChannels/Guide", [{ body: [{ "Id": "c1", "Name": "Movies", "Programs": [
        { "ItemId": "now", "Name": "Lighthouse", "Type": "Movie", "StartUtc": iso(server), "EndUtc": iso(server + left), "StartPositionSeconds": joinSeconds }
        { "ItemId": "later", "Name": "Harbour", "Type": "Movie", "StartUtc": iso(server + left), "EndUtc": iso(server + left + 3600), "StartPositionSeconds": 0 }
    ] }] }])
end sub

sub onNow(rig as object, server as integer, left as integer)
    rig.on("GET", "/VirtualChannels/c1/NowPlaying", [{ body: { "ItemId": "now", "StartPositionSeconds": 600.5, "StartUtc": iso(server - 600), "EndUtc": iso(server + left) } }])
end sub

function label(skew as integer, text as string) as string
    return "server " + skew.toStr() + " s ahead: " + text
end function

' OK on what is on tunes in, rather than saying it airs later.
sub testGuideTunes(t as object, skew as integer)
    rig = channelServer()
    server = deviceTime() + skew
    guideAt(rig, server, 60)
    onNow(rig, server, 60)
    guide = CreateObject("roSGNode", "GuideScreen")
    rig.run()
    rig.press(guide, "OK")
    rig.run()
    eq(t, label(skew, "no detail over the grid"), guide.findNode("detailOverlay").visible, false)
    eq(t, label(skew, "asked the channel"), rig.sent("/NowPlaying").count(), 1)
    eq(t, label(skew, "tuned in"), guide.playItem <> invalid and guide.playItem.item <> invalid, true)
end sub

' The next one, a minute away, has yet to start.
sub testGuideLater(t as object, skew as integer)
    rig = channelServer()
    guideAt(rig, deviceTime() + skew, 60)
    guide = CreateObject("roSGNode", "GuideScreen")
    rig.run()
    rig.press(guide, "right")
    rig.press(guide, "OK")
    rig.run()
    eq(t, label(skew, "the next one opens its detail"), guide.findNode("detailOverlay").visible, true)
    eq(t, label(skew, "and isn't tuned"), rig.sent("/NowPlaying").count(), 0)
end sub

function tuneToBreak(rig as object, breakUntil as integer) as object
    player = CreateObject("roSGNode", "PlayerScreen")
    player.channelContext = { channelId: "c1", channelName: "Movies", startPositionSeconds: 0, nextItemId: "", breakUntil: breakUntil }
    player.itemData = { "Id": "now", "Type": "Movie", "Name": "Lighthouse" }
    return player
end function

' Seconds the card says are left, -1 without a count.
function secondsLeft(player as object) as integer
    parts = player.findNode("upNextCountdown").text.Replace("starts in ", "").Split(":")
    if parts.count() <> 2 then return -1
    return parts[0].toInt() * 60 + parts[1].toInt()
end function

function near(actual as integer, expected as integer) as boolean
    return Abs(actual - expected) <= 3
end function

' Home's row read the channels before: the card counts by that answer.
sub testBreakAfterHome(t as object, skew as integer)
    rig = channelServer()
    server = deviceTime() + skew
    rig.on("GET", "/VirtualChannels", [{ body: [{ "Id": "c1", "Name": "Movies" }] }])
    onNow(rig, server, 600)
    ask(t, rig, { action: "getChannelCards" })
    rig.on("GET", "/VirtualChannels/Guide", [{ code: 500 }])
    player = tuneToBreak(rig, server + 90)
    eq(t, label(skew, "the break card is up"), player.findNode("upNextCard").visible, true)
    eq(t, label(skew, "90 s to go"), near(secondsLeft(player), 90), true)
    rig.run()
    eq(t, label(skew, "nothing streams yet"), rig.sent("/PlaybackInfo").count(), 0)

    player = tuneToBreak(rig, server - 1)
    rig.run()
    eq(t, label(skew, "a break that is over plays at once"), rig.sent("/PlaybackInfo").count(), 1)
end sub

' The first answer of all is a break's: the guide it asks for has the time.
sub testFirstBreak(t as object, skew as integer)
    rig = channelServer()
    server = deviceTime() + skew
    guideAt(rig, server, 90)
    player = tuneToBreak(rig, server + 90)
    rig.run()
    if player.findNode("upNextCard").visible then rig.call(player, "tickUpNext", [])
    rig.run()
    eq(t, label(skew, "first answer a break: the card is up"), player.findNode("upNextCard").visible, true)
    eq(t, label(skew, "first answer a break: 90 s to go"), near(secondsLeft(player), 90), true)
    eq(t, label(skew, "first answer a break: nothing streams yet"), rig.sent("/PlaybackInfo").count(), 0)
end sub

' Nothing can tell the time: the device's clock ends the break, once asked.
sub testFirstBreakUnknown(t as object)
    rig = channelServer()
    rig.on("GET", "/VirtualChannels/Guide", [{ code: 500 }])
    player = tuneToBreak(rig, deviceTime() - 5)
    rig.run()
    if player.findNode("upNextCard").visible then rig.call(player, "tickUpNext", [])
    rig.run()
    eq(t, "no time to be had: the programme starts", rig.sent("/PlaybackInfo").count(), 1)
end sub

' Half a minute left on the server.
sub testBanner(t as object, skew as integer)
    rig = channelServer()
    guideAt(rig, deviceTime() + skew, 30)
    player = CreateObject("roSGNode", "PlayerScreen")
    player.channelContext = { channelId: "c1", channelName: "Movies", startPositionSeconds: 600, nextItemId: "", breakUntil: 0 }
    player.itemData = { "Id": "now", "Type": "Movie", "Name": "Lighthouse" }
    rig.run()
    has(t, label(skew, "banner: on now"), player.findNode("bannerNow").text, "Lighthouse")
    has(t, label(skew, "banner: next"), player.findNode("bannerNext").text, "Harbour")
end sub

sub remind(rig as object, startEpoch as integer)
    rig.store("reminders", "list", FormatJson([{ key: "c1|" + startEpoch.toStr(), channelId: "c1", channelName: "Movies", title: "Harbour", startEpoch: startEpoch, endEpoch: startEpoch + 3600 }]))
end sub

function banner(rig as object) as object
    node = CreateObject("roSGNode", "ReminderBanner")
    node.active = true
    rig.run()
    return node
end function

' Four minutes before the start on the server: rings, and says so. Ten: not
' yet. Seven minutes of skew is past both of a reminder's 5-minute windows.
sub testReminder(t as object, skew as integer)
    rig = channelServer()
    server = deviceTime() + skew
    guideAt(rig, server, 240)
    remind(rig, server + 240)
    node = banner(rig)
    eq(t, label(skew, "reminder rings"), node.findNode("panel").visible, true)
    has(t, label(skew, "reminder's minutes"), node.findNode("detail").text, "Starts in 4 min")

    rig = channelServer()
    guideAt(rig, server, 600)
    remind(rig, server + 600)
    node = banner(rig)
    eq(t, label(skew, "reminder waits"), node.findNode("panel").visible, false)
    has(t, label(skew, "reminder is kept"), rig.stored("reminders", "list"), "Harbour")
end sub

' "Remind me" on a clock ten minutes ahead, for a start in two.
sub testReminderKept(t as object)
    rig = channelServer()
    guideAt(rig, deviceTime() - 600, 120)
    guide = CreateObject("roSGNode", "GuideScreen")
    rig.run()
    rig.press(guide, "right")
    rig.press(guide, "options")
    has(t, "remind me: marked", guide.findNode("rowsGroup").getChild(1).getChild(4).text, "REMINDER SET")
    has(t, "remind me: stored", rig.stored("reminders", "list"), "Harbour")
end sub

' The time can't be had: this device's clock, asked for once.
sub testReminderGuideFails(t as object)
    rig = channelServer()
    rig.on("GET", "/VirtualChannels/Guide", [{ code: 500 }])
    remind(rig, deviceTime() + 240)
    node = banner(rig)
    eq(t, "no guide: rings by the device", node.findNode("panel").visible, true)
    rig.call(node, "hide", [])
    node.findNode("checkTimer").fire = true
    rig.run()
    eq(t, "no guide: asked once", rig.sent("/VirtualChannels/Guide").count(), 1)

    rig = channelServer()
    node = banner(rig)
    eq(t, "no reminders: nothing asked", rig.sent("/VirtualChannels").count(), 0)
end sub

' Another server's clock is another clock, and a request that names its own
' server says nothing about the active one.
sub testOtherServer(t as object)
    rig = channelServer()
    guideAt(rig, deviceTime() + 600, 60)
    ask(t, rig, { action: "getGuide", hours: 1, server: { url: "https://other.test", token: "x", userId: "u2" } })
    eq(t, "another server's guide", rig.global().serverClock.count(), 0)
    ask(t, rig, { action: "getGuide", hours: 1 })
    ahead = 0
    if rig.global().serverClock.ahead <> invalid then ahead = rig.global().serverClock.ahead
    eq(t, "the active server's", near(ahead, 600), true)
    rig.global().serverUrl = "https://second.test"
    player = tuneToBreak(rig, deviceTime() + 90)
    eq(t, "after a server switch the first one's clock is out", near(secondsLeft(player), 90), true)
end sub

function utc(text as string) as integer
    dt = CreateObject("roDateTime")
    dt.FromISO8601String(text)
    return dt.AsSeconds()
end function

' The day buttons go to 18:00 on their own day, whatever today's offset is.
' The clocks go forward on 14 March 2027 and back on 7 November 2027.
sub testClockChange(t as object)
    rig = channelServer()
    rig.zone("America/New_York")
    guide = CreateObject("roSGNode", "GuideScreen")
    spring = utc("2027-03-13T05:00:00")
    autumn = utc("2027-11-06T04:00:00")
    eq(t, "the day before the clocks go forward", iso(rig.call(guide, "localDayAt", [spring, 0, 18])), "2027-03-13T23:00:00.0000000Z")
    eq(t, "the day they go forward", iso(rig.call(guide, "localDayAt", [spring, 1, 18])), "2027-03-14T22:00:00.0000000Z")
    eq(t, "days after", iso(rig.call(guide, "localDayAt", [spring, 5, 18])), "2027-03-18T22:00:00.0000000Z")
    eq(t, "the day before they go back", iso(rig.call(guide, "localDayAt", [autumn, 0, 18])), "2027-11-06T22:00:00.0000000Z")
    eq(t, "the day they go back", iso(rig.call(guide, "localDayAt", [autumn, 1, 18])), "2027-11-07T23:00:00.0000000Z")
    eq(t, "from that day itself", iso(rig.call(guide, "localDayAt", [utc("2027-03-14T05:00:00"), 0, 18])), "2027-03-14T22:00:00.0000000Z")
end sub
