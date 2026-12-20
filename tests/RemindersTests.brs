' Off-device tests for the pure halves of source/utils/Reminders.bs: which
' reminders are still live, and which one rings now (lead and grace windows).

sub main()
    t = { passed: 0, failed: 0 }

    testKey(t)
    testLive(t)
    testDue(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else if (type(actual) = "String" or type(actual) = "roString") and (type(expected) = "String" or type(expected) = "roString") and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

function reminder(channel as string, startEpoch as integer) as object
    return { key: Reminders_keyFor(channel, startEpoch), startEpoch: startEpoch }
end function

sub testKey(t as object)
    eq(t, "one airing", Reminders_keyFor("ch1", 1000), "ch1|1000")
    eq(t, "another day is another reminder", Reminders_keyFor("ch1", 1000) <> Reminders_keyFor("ch1", 87400), true)
end sub

sub testLive(t as object)
    now = 10000
    ' (The off-device interpreter's SortBy does not reorder an array of
    ' associative arrays, so the input is already in order here.)
    list = [reminder("c", 9000), reminder("c", 9701), reminder("c", 12000), { key: "nostart" }]
    live = Reminders_liveOf(list, now)
    ' 9700 is the last start still inside its 300 s grace at now = 10000.
    eq(t, "a started-long-ago one is dropped", live.count(), 2)
    eq(t, "kept in order", live[0].startEpoch, 9701)
    eq(t, "then later", live[1].startEpoch, 12000)
    eq(t, "exactly at the end of grace is dropped", Reminders_liveOf([reminder("c", 9700)], now).count(), 0)
    eq(t, "empty", Reminders_liveOf([], now).count(), 0)
end sub

sub testDue(t as object)
    r = reminder("c", 10000)
    eq(t, "not before the lead window", Reminders_dueIn([r], 9699, {}) = invalid, true)
    eq(t, "at the lead edge", Reminders_dueIn([r], 9700, {}).key, r.key)
    eq(t, "at the start", Reminders_dueIn([r], 10000, {}).key, r.key)
    eq(t, "a minute late still offers it", Reminders_dueIn([r], 10060, {}).key, r.key)
    eq(t, "one second short of the grace end", Reminders_dueIn([r], 10299, {}).key, r.key)
    eq(t, "past the grace", Reminders_dueIn([r], 10300, {}) = invalid, true)
    eq(t, "not twice in a session", Reminders_dueIn([r], 10000, { "c|10000": true }) = invalid, true)
    later = reminder("c", 10100)
    eq(t, "a shown one yields to the later", Reminders_dueIn([r, later], 10000, { "c|10000": true }).key, later.key)
    eq(t, "none", Reminders_dueIn([], 10000, {}) = invalid, true)
end sub
