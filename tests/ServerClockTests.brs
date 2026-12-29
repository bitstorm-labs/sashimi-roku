' Off-device tests for the pure half of source/utils/ServerClock.bs: what an
' answer says of the server's time, and what a channel has on by it, for a
' device clock that is behind, ahead or right (#410).
' (Small epochs: a 10-digit literal is not an Integer in this interpreter.)

sub main()
    t = { passed: 0, failed: 0 }
    testBehind(t)
    testAhead(t)
    testRight(t)
    testSlowAnswer(t)
    testEarlierBelief(t)
    testGuideTime(t)
    testNowPlayingTime(t)
    testOnAndNext(t)
    testKeptPerServer(t)
    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": got "; actual; " expected "; expected
    end if
end sub

function prog(startEpoch as integer, endEpoch as integer, joinSeconds = 0 as integer) as object
    return { startEpoch: startEpoch, endEpoch: endEpoch, joinSeconds: joinSeconds }
end function

' The guide the server makes at `server`: one programme on for ten minutes
' with `left` seconds to go, and an hour of the next.
function guideAt(server as integer, left as integer) as object
    return [{ programs: [prog(server, server + left, 600), prog(server + left, server + left + 3600)] }]
end function

' The time the device then goes by, the guide asked for and answered at `device`.
function timeAfter(guide as object, device as integer) as integer
    return device + ServerClock_aheadAfter(0, ServerClock_guideTime(guide), device, device)
end function

sub testBehind(t as object)
    device = 1000000
    guide = guideAt(device + 40, 1200)
    now = timeAfter(guide, device)
    eq(t, "behind: the server's time", now, device + 40)
    eq(t, "behind: what is on is on", ServerClock_isOn(guide[0].programs[0], now), true)
    eq(t, "behind: the next is not", ServerClock_isOn(guide[0].programs[1], now), false)
    eq(t, "hours behind", timeAfter(guideAt(device + 10800, 1200), device), device + 10800)
end sub

sub testAhead(t as object)
    device = 1000000
    guide = guideAt(device - 40, 20)
    now = timeAfter(guide, device)
    eq(t, "ahead: the server's time", now, device - 40)
    eq(t, "ahead: what is on is on", ServerClock_isOn(guide[0].programs[0], now), true)
    eq(t, "ahead: the next is not", ServerClock_isOn(guide[0].programs[1], now), false)
end sub

sub testRight(t as object)
    device = 1000000
    eq(t, "right: left alone", timeAfter(guideAt(device, 1200), device), device)
end sub

' The server read its clock at some moment while the device waited.
sub testSlowAnswer(t as object)
    eq(t, "slow answer, clock right", ServerClock_aheadAfter(0, 1001, 1000, 1012), 0)
    eq(t, "slow answer, clock behind", ServerClock_aheadAfter(0, 1041, 1000, 1012), 29)
    eq(t, "slow answer, clock ahead", ServerClock_aheadAfter(0, 961, 1000, 1012), -39)
end sub

sub testEarlierBelief(t as object)
    eq(t, "a slow answer keeps what a quick one said", ServerClock_aheadAfter(40, 1041, 1000, 1012), 40)
    eq(t, "a quick answer corrects a slow one", ServerClock_aheadAfter(29, 1040, 1000, 1000), 40)
    eq(t, "a clock put right since", ServerClock_aheadAfter(40, 1000, 1000, 1001), 0)
end sub

sub testGuideTime(t as object)
    eq(t, "no channels", ServerClock_guideTime([]), 0)
    eq(t, "nothing scheduled", ServerClock_guideTime([{ programs: [] }]), 0)
    eq(t, "nothing on: the next says nothing", ServerClock_guideTime([{ programs: [prog(5000, 6000)] }]), 0)
    eq(t, "an off-air channel first", ServerClock_guideTime([{ programs: [prog(5000, 6000)] }, { programs: [prog(4000, 6000, 30)] }]), 4000)
    eq(t, "only a channel's first counts", ServerClock_guideTime([{ programs: [prog(4000, 6000), prog(6000, 7000, 30)] }]), 0)
end sub

sub testNowPlayingTime(t as object)
    eq(t, "under way", ServerClock_nowPlayingTime(5000, "2026-01-01T00:00:00Z", 600, false), 5600)
    eq(t, "just begun", ServerClock_nowPlayingTime(5000, "2026-01-01T00:00:00Z", 0, false), 5000)
    eq(t, "the dropped part of a second counts", ServerClock_nowPlayingTime(5000, "2026-01-01T00:00:00.7500000Z", 600.5, false), 5601)
    eq(t, "a break doesn't say", ServerClock_nowPlayingTime(5000, "2026-01-01T00:00:00Z", 0, true), 0)
    eq(t, "no start", ServerClock_nowPlayingTime(0, "", 600, false), 0)
    eq(t, "no offset", ServerClock_nowPlayingTime(5000, "2026-01-01T00:00:00Z", invalid, false), 0)
end sub

sub testOnAndNext(t as object)
    programs = [prog(1000, 2000), prog(2000, 3000), prog(3200, 4000)]
    r = ServerClock_onAndNext(programs, 1500)
    eq(t, "on", r.current.startEpoch, 1000)
    eq(t, "next", r.upNext.startEpoch, 2000)
    eq(t, "the last second is still on", ServerClock_onAndNext(programs, 1999).current.startEpoch, 1000)
    r = ServerClock_onAndNext(programs, 2000)
    eq(t, "at the boundary the next is on", r.current.startEpoch, 2000)
    r = ServerClock_onAndNext(programs, 3100)
    eq(t, "a gap has nothing on", r.current = invalid, true)
    eq(t, "and a next", r.upNext.startEpoch, 3200)
    r = ServerClock_onAndNext(programs, 5000)
    eq(t, "all over", r.current = invalid and r.upNext = invalid, true)
end sub

sub testKeptPerServer(t as object)
    clock = { url: "https://a.test", ahead: 40 }
    eq(t, "this server's", ServerClock_isFor(clock, "https://a.test"), true)
    eq(t, "another server's", ServerClock_isFor(clock, "https://b.test"), false)
    eq(t, "none yet", ServerClock_isFor({}, "https://a.test"), false)
    eq(t, "no field", ServerClock_isFor(invalid, "https://a.test"), false)
end sub
