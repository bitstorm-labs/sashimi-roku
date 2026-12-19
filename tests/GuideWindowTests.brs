' Off-device tests for source/utils/GuideWindow.bs: the Stations guide keeps
' the viewer's place in time across a reload.

sub main()
    t = { passed: 0, failed: 0 }
    testStartAfterLoad(t)
    testJumpAfterLoad(t)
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

sub testStartAfterLoad(t as object)
    now = 1000000
    eq(t, "first load starts now", GuideWindow_startAfterLoad(0, now, false), now)
    ' Browsing Saturday evening when a channel change reloads the guide.
    eq(t, "reload keeps a later window", GuideWindow_startAfterLoad(now + 3 * 86400, now, true), now + 3 * 86400)
    ' The viewer was on "now", which has moved on: follow it.
    eq(t, "reload on now follows now", GuideWindow_startAfterLoad(now - 600, now, true), now)
    eq(t, "start at now", GuideWindow_startAfterLoad(now, now, true), now)
end sub

sub testJumpAfterLoad(t as object)
    eq(t, "kept window keeps its chip", GuideWindow_jumpAfterLoad(3, true, 8), 3)
    eq(t, "reset window is Now", GuideWindow_jumpAfterLoad(3, false, 8), 0)
    eq(t, "chip gone", GuideWindow_jumpAfterLoad(8, true, 8), 0)
end sub
