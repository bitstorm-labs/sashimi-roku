' Off-device tests for source/utils/PlayerSession.bs, run by tests/run.js
' against the transpiled module (out/source/utils/PlayerSession.brs): which
' API answers a player that has already closed may still act on.

sub main()
    t = { passed: 0, failed: 0 }

    testPlaybackNeverRestartsAfterClose(t)
    testWatchStateWritesStillLand(t)
    testPositionDuringRestart(t)
    testProgressReportsCollapse(t)
    testStreamRequestsJumpTheQueue(t)
    testSupersededStreamAnswer(t)
    testTrickplayFitsTexture(t)
    testErrorRetry(t)
    testSilentFile(t)
    testOriginalOnly(t)
    testStallAction(t)
    testHidesFileSubtitles(t)
    testStopReports(t)
    testEndOfPlayback(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

' Back during "Loading..." or "Lowering quality...", then the stream answer:
' it used to set the off-screen Video node playing and report a start the
' server never saw stopped. A channel's roll-over and flip answers lead to the
' same place through a new item.
sub testPlaybackNeverRestartsAfterClose(t as object)
    eq(t, "stream answer", PlayerSession_actsAfterClose("getPlaybackStream"), false)
    eq(t, "channel roll-over", PlayerSession_actsAfterClose("getChannelNowPlaying"), false)
    eq(t, "channel next item", PlayerSession_actsAfterClose("getItem"), false)
    eq(t, "station guide", PlayerSession_actsAfterClose("getGuide"), false)
    eq(t, "next-episode lookup", PlayerSession_actsAfterClose("getSiblingEpisodes"), false)
    eq(t, "intro segments", PlayerSession_actsAfterClose("getIntroSegments"), false)
    eq(t, "unknown action", PlayerSession_actsAfterClose("somethingNew"), false)
    eq(t, "no action", PlayerSession_actsAfterClose(invalid), false)
end sub

' The stop report and mark-played are queued as the player closes; their
' answers bump watchStateVersion so the detail screen underneath re-reads.
sub testWatchStateWritesStillLand(t as object)
    eq(t, "stop report", PlayerSession_actsAfterClose("reportStopped"), true)
    eq(t, "mark played", PlayerSession_actsAfterClose("markPlayed"), true)
end sub

' A subtitle/audio/quality restart stops the Video node, which may then read
' 0; Back before the new stream plays must still report where the viewer was.
sub testPositionDuringRestart(t as object)
    eq(t, "restart pending: the resume point", PlayerSession_trackedPosition(0, 1920), 1920.0)
    eq(t, "restart at the start", PlayerSession_trackedPosition(0, 0), 0.0)
    eq(t, "playing: the node's position", PlayerSession_trackedPosition(1925.5, -1), 1925.5)
    eq(t, "no position yet", PlayerSession_trackedPosition(invalid, -1), 0.0)

    ' The new stream's content is set (pending cleared, PlayStart 1920
    ' awaited): its node can read 0 before it seeks, and that is still 1920.
    eq(t, "new node before its seek", PlayerSession_trackedPosition(0, -1, 1920), 1920.0)
    eq(t, "still waiting after a 0", PlayerSession_awaitAfter(0, 1920), 1920)
    eq(t, "first real position counts", PlayerSession_trackedPosition(1920.4, -1, 1920), 1920.4)
    eq(t, "and ends the wait", PlayerSession_awaitAfter(1920.4, 1920), -1)
    eq(t, "nothing awaited", PlayerSession_awaitAfter(0, -1), -1)
    eq(t, "restart at the start awaits nothing", PlayerSession_trackedPosition(0, -1, 0), 0.0)
end sub

function actions(q as object) as string
    names = []
    for each r in q
        names.push(r.action)
    end for
    return names.Join(",")
end function

' Every 5 s a progress report; on a stalled link each waits up to 30 s, so
' only the newest one is kept waiting.
sub testProgressReportsCollapse(t as object)
    q = []
    q = PlayerSession_enqueued(q, { action: "reportProgress", positionTicks: 1 })
    q = PlayerSession_enqueued(q, { action: "getIntroSegments" })
    q = PlayerSession_enqueued(q, { action: "reportProgress", positionTicks: 2 })
    q = PlayerSession_enqueued(q, { action: "reportProgress", positionTicks: 3 })
    eq(t, "one progress report waits", actions(q), "getIntroSegments,reportProgress")
    eq(t, "and it is the newest", q[1].positionTicks, 3)
    q = PlayerSession_enqueued(q, { action: "reportStopped" })
    eq(t, "other reports queue behind it", actions(q), "getIntroSegments,reportProgress,reportStopped")
    eq(t, "an empty queue takes one", actions(PlayerSession_enqueued(invalid, { action: "reportProgress" })), "reportProgress")
end sub

' The step-down's stop and stream request go ahead of what is queued, in the
' order they were made.
sub testStreamRequestsJumpTheQueue(t as object)
    q = []
    q = PlayerSession_enqueued(q, { action: "reportStart" })
    q = PlayerSession_enqueued(q, { action: "reportProgress" })
    q = PlayerSession_enqueued(q, { action: "stopEncoding" })
    eq(t, "stop goes first", actions(q), "stopEncoding,reportStart,reportProgress")
    q = PlayerSession_enqueued(q, { action: "getPlaybackStream" })
    eq(t, "stream request after the stop", actions(q), "stopEncoding,getPlaybackStream,reportStart,reportProgress")
    q = PlayerSession_enqueued(q, { action: "markPlayed" })
    eq(t, "others still at the back", actions(q), "stopEncoding,getPlaybackStream,reportStart,reportProgress,markPlayed")
    eq(t, "alone in the queue", actions(PlayerSession_enqueued([], { action: "getPlaybackStream" })), "getPlaybackStream")
    eq(t, "behind other stream requests", actions(PlayerSession_enqueued([{ action: "getPlaybackStream" }], { action: "stopEncoding" })), "getPlaybackStream,stopEncoding")
end sub

' A second restart before the first one's answer: that answer is never
' played, so its encode is the one to stop.
sub testSupersededStreamAnswer(t as object)
    eq(t, "newest answer plays", PlayerSession_streamSuperseded(0), false)
    eq(t, "a newer request is out", PlayerSession_streamSuperseded(1), true)
    eq(t, "HLS transcode is an encode", PlayerSession_isEncode("Transcode", "hls"), true)
    eq(t, "Plex remux over HLS is one", PlayerSession_isEncode("DirectStream", "hls"), true)
    eq(t, "direct play is not", PlayerSession_isEncode("DirectPlay", "mp4"), false)
    eq(t, "nothing known", PlayerSession_isEncode(invalid, invalid), false)
end sub

function tp(width as integer, height as integer, tiles as integer) as object
    return { Width: width, Height: height, TileWidth: tiles, TileHeight: tiles, ThumbnailCount: 500, Interval: 10000 }
end function

' Jellyfin's default 10x10 sheets at 320 px are 3200x1800, past the 2048
' texture limit: the next smaller width, else none.
sub testTrickplayFitsTexture(t as object)
    pick = PlayerSession_trickplayPick({ src: { "320": tp(320, 180, 10), "160": tp(160, 90, 10) } })
    eq(t, "default sheet too big: smaller width", pick.Width, 160)
    eq(t, "only an oversized sheet: none", PlayerSession_trickplayPick({ src: { "320": tp(320, 180, 10) } }) = invalid, true)
    pick = PlayerSession_trickplayPick({ src: { "320": tp(320, 180, 6), "480": tp(480, 270, 6) } })
    eq(t, "6x6 at 320 fits (1920x1080)", pick.Width, 320)
    eq(t, "exactly 2048 fits", PlayerSession_trickplayPick({ src: { "256": tp(256, 144, 8) } }).Width, 256)
    tall = { Width: 200, Height: 300, TileWidth: 5, TileHeight: 7, Interval: 10000 }
    eq(t, "too tall", PlayerSession_trickplayPick({ src: { "200": tall } }) = invalid, true)
    noRows = { Width: 320, Height: 180, TileWidth: 6, Interval: 10000 }
    eq(t, "no TileHeight is one row", PlayerSession_trickplayPick({ src: { "320": noRows } }).Width, 320)
    eq(t, "no interval", PlayerSession_trickplayPick({ src: { "320": { Width: 320, Height: 180, TileWidth: 6, TileHeight: 6, Interval: 0 } } }) = invalid, true)
    eq(t, "no info", PlayerSession_trickplayPick(invalid) = invalid, true)
    eq(t, "across sources", PlayerSession_trickplayPick({ a: { "160": tp(160, 90, 10) }, b: { "240": tp(240, 135, 8) } }).Width, 240)
end sub

function failed(playMethod as string, streamFormat as string, forced as boolean, started as boolean) as object
    return { directPlayOnly: false, forced: forced, playMethod: playMethod, streamFormat: streamFormat, videoCopied: true, started: started, nearEnd: false }
end function

function retryOf(ctx as object) as string
    r = PlayerSession_errorRetry(ctx)
    return r.action + " " + r.forbidCopy.ToStr()
end function

' A rejected direct play retries once as a forced transcode, which may remux.
' If that remux fails too, what follows re-encodes (forbidCopy) or ends in
' the error dialog: never the same remux again.
sub testErrorRetry(t as object)
    eq(t, "direct play fails: forced retry", retryOf(failed("DirectPlay", "mp4", false, false)), "transcode false")
    eq(t, "forced remux fails: step down, re-encoding", retryOf(failed("DirectStream", "hls", true, false)), "stepDown true")
    eq(t, "Plex remux first, fails: retry re-encodes", retryOf(failed("DirectStream", "hls", false, false)), "transcode true")
    ctx = failed("Transcode", "hls", true, false)
    eq(t, "Jellyfin forced remux fails: re-encode", retryOf(ctx), "stepDown true")
    ctx.videoCopied = false
    eq(t, "a re-encode that fails: plain step down", retryOf(ctx), "stepDown false")
    eq(t, "mid-stream stall: step down, copy fine", retryOf(failed("DirectStream", "hls", true, true)), "stepDown false")
    near = failed("Transcode", "hls", true, true)
    near.nearEnd = true
    eq(t, "error at the end: dialog", retryOf(near), "error false")
    opted = failed("DirectPlay", "mkv", false, false)
    opted.directPlayOnly = true
    eq(t, "Always Play Original: dialog", retryOf(opted), "error false")
end sub

function playing(audioFormat as dynamic) as object
    return { playMethod: "DirectPlay", streamFormat: "mkv", audioTracks: [{ index: 1 }], audioFormat: audioFormat, forced: false }
end function

' DTS with nothing to take it plays with no sound and no error.
sub testSilentFile(t as object)
    eq(t, "no playable audio", PlayerSession_silentFile(playing("none")), true)
    eq(t, "ac3 plays", PlayerSession_silentFile(playing("ac3")), false)
    eq(t, "dts passed through", PlayerSession_silentFile(playing("dts")), false)
    eq(t, "not known yet", PlayerSession_silentFile(playing("")), false)
    eq(t, "unknown is not none", PlayerSession_silentFile(playing("unknown")), false)
    eq(t, "no reading", PlayerSession_silentFile(playing(invalid)), false)
    noTracks = playing("none")
    noTracks.audioTracks = []
    eq(t, "a file without audio", PlayerSession_silentFile(noTracks), false)
    retried = playing("none")
    retried.forced = true
    eq(t, "one retry only", PlayerSession_silentFile(retried), false)
    hls = playing("none")
    hls.playMethod = "DirectStream"
    hls.streamFormat = "hls"
    eq(t, "not a transcode", PlayerSession_silentFile(hls), false)
end sub

sub testOriginalOnly(t as object)
    eq(t, "the file itself", PlayerSession_originalOnly(true, "DirectPlay", false), true)
    eq(t, "setting off", PlayerSession_originalOnly(false, "DirectPlay", false), false)
    eq(t, "burned subtitle", PlayerSession_originalOnly(true, "Transcode", false), false)
    eq(t, "Plex remux of a silent file", PlayerSession_originalOnly(true, "DirectStream", true), false)
end sub

function stalled(streamFormat as string, started as boolean, originalOnly as boolean, waits as integer) as object
    return { streamFormat: streamFormat, started: started, forced: false, originalOnly: originalOnly, waits: waits }
end function

' An mkv that has not started after 30 s is reading its index.
sub testStallAction(t as object)
    eq(t, "hls: the link", PlayerSession_stallAction(stalled("hls", false, false, 0)), "stepDown")
    eq(t, "mp4: the link", PlayerSession_stallAction(stalled("mp4", false, false, 0)), "stepDown")
    eq(t, "mkv that has played: the link", PlayerSession_stallAction(stalled("mkv", true, false, 0)), "stepDown")
    eq(t, "mkv not started: the server's copy", PlayerSession_stallAction(stalled("mkv", false, false, 0)), "transcode")
    eq(t, "originals only: wait", PlayerSession_stallAction(stalled("mkv", false, true, 0)), "wait")
    eq(t, "and once more", PlayerSession_stallAction(stalled("mkv", false, true, 1)), "wait")
    eq(t, "90 s is enough", PlayerSession_stallAction(stalled("mkv", false, true, 2)), "stepDown")
    hevc = stalled("mkv", false, false, 0)
    hevc.noCopy = true
    eq(t, "no copy: wait", PlayerSession_stallAction(hevc), "wait")
    hevc.waits = 1
    eq(t, "no copy: once more", PlayerSession_stallAction(hevc), "wait")
    hevc.waits = 2
    eq(t, "no copy, 90 s: the re-encode", PlayerSession_stallAction(hevc), "transcode")
    again = stalled("mkv", false, false, 0)
    again.forced = true
    eq(t, "one retry", PlayerSession_stallAction(again), "stepDown")
end sub

sub testHidesFileSubtitles(t as object)
    subs = [{ index: 2 }]
    eq(t, "file with subtitles", PlayerSession_hidesFileSubtitles("DirectPlay", "mkv", subs), true)
    eq(t, "none listed: Roku's own", PlayerSession_hidesFileSubtitles("DirectPlay", "mp4", []), false)
    eq(t, "server stream", PlayerSession_hidesFileSubtitles("Transcode", "hls", subs), false)
    eq(t, "no list", PlayerSession_hidesFileSubtitles("DirectPlay", "mkv", invalid), false)
end sub

' What closing the player tells the server. Back during "Loading..." has no
' session to close: it used to POST position 0 and reset the bookmark.
sub testStopReports(t as object)
    eq(t, "a started session is stopped", PlayerSession_closeAction(true), "reportStop")
    eq(t, "Back during Loading reports nothing", PlayerSession_closeAction(false), "stopEncode")
    eq(t, "whole seconds in ticks", PlayerSession_stopTicks(1920.9), 19200000000&)
    eq(t, "zero position", PlayerSession_stopTicks(0), 0&)
    eq(t, "a negative position is zero", PlayerSession_stopTicks(-3), 0&)
    eq(t, "no position is zero", PlayerSession_stopTicks(invalid), 0&)

    plan = PlayerSession_stopPlan(false, false, true)
    eq(t, "a normal stop is sent", plan.send, true)
    eq(t, "and the report ends the encode", plan.stopEncode, false)
    plan = PlayerSession_stopPlan(true, false, true)
    eq(t, "never twice (send)", plan.send, false)
    eq(t, "never twice (encode)", plan.stopEncode, false)
    plan = PlayerSession_stopPlan(false, true, true)
    eq(t, "a channel reports nothing (it would mark episodes played)", plan.send, false)
    eq(t, "but its transcode still ends", plan.stopEncode, true)
    plan = PlayerSession_stopPlan(true, true, true)
    eq(t, "a channel stopped already does nothing", plan.stopEncode, false)
    eq(t, "no item, no report", PlayerSession_stopPlan(false, false, false).send, false)
end sub

sub testEndOfPlayback(t as object)
    eq(t, "the runtime is where it ended", PlayerSession_endTicks(36000000000&, 100&), 36000000000&)
    eq(t, "no runtime: where the node was", PlayerSession_endTicks(0, 5000&), 5000&)
    eq(t, "unknown runtime: where the node was", PlayerSession_endTicks(invalid, 5000&), 5000&)

    c = PlayerSession_afterEnd(true, true)
    eq(t, "a channel rolls on", c.route, "rollChannel")
    eq(t, "and marks nothing played", c.markPlayed, false)
    e = PlayerSession_afterEnd(false, true)
    eq(t, "an episode with a next one goes to Up Next", e.route, "upNext")
    eq(t, "and is marked played", e.markPlayed, true)
    d = PlayerSession_afterEnd(false, false)
    eq(t, "anything else is done", d.route, "done")
    eq(t, "and is marked played", d.markPlayed, true)
end sub
