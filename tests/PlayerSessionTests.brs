' Off-device tests for source/utils/PlayerSession.bs, run by tests/run.js
' against the transpiled module (out/source/utils/PlayerSession.brs): which
' API answers a player that has already closed may still act on.

sub main()
    t = { passed: 0, failed: 0 }

    testPlaybackNeverRestartsAfterClose(t)
    testWatchStateWritesStillLand(t)
    testPositionDuringRestart(t)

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
