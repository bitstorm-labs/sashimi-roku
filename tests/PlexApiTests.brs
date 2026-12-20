' Off-device tests for components/tasks/PlexApi.bs. Only the part that needs
' no network: an action Plex has no handler for answers `unsupported`
' without touching a server (the handlers themselves need a device).

sub main()
    t = { passed: 0, failed: 0 }
    testUnsupported(t)
    testDurations(t)
    testRequestHelpers(t)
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

sub testUnsupported(t as object)
    for each action in ["getChannelGuide", "lists", "wrapped", "adminSessions", "markFavorite", "bogus"]
        r = PlexApi_handle({ action: action })
        eq(t, action + " success", r.success, false)
        eq(t, action + " action", r.action, action)
        eq(t, action + " unsupported", r.unsupported, true)
    end for
    eq(t, "no action", PlexApi_handle({}).action, "")
end sub

' Timeline reports' durations: one entry per item, the oldest dropped past
' the cap (it grew by one entry per item played for as long as the app ran).
sub testDurations(t as object)
    d = invalid
    eq(t, "none yet", PlexApi_rememberedDuration(d, "1") = invalid, true)
    for i = 1 to 20
        d = PlexApi_rememberDuration(d, str(i).Trim(), i * 1000)
    end for
    eq(t, "capped", d.ms.Count(), 8)
    eq(t, "order capped", d.order.count(), 8)
    eq(t, "newest kept", PlexApi_rememberedDuration(d, "20"), 20000)
    eq(t, "oldest kept", PlexApi_rememberedDuration(d, "13"), 13000)
    eq(t, "older dropped", PlexApi_rememberedDuration(d, "12") = invalid, true)
    ' Playing 13 again makes it the newest: the next item drops 14 instead.
    d = PlexApi_rememberDuration(d, "13", 13500)
    d = PlexApi_rememberDuration(d, "21", 21000)
    eq(t, "replayed kept", PlexApi_rememberedDuration(d, "13"), 13500)
    eq(t, "next oldest dropped", PlexApi_rememberedDuration(d, "14") = invalid, true)
    eq(t, "still capped", d.ms.Count(), 8)
end sub

' How a request's optional fields and paging reach the Plex wire.
sub testRequestHelpers(t as object)
    eq(t, "a given option wins", PlexApi_opt({ limit: 5 }, "limit", 20), 5)
    eq(t, "a missing option falls back", PlexApi_opt({}, "limit", 20), 20)
    eq(t, "a false option is still given", PlexApi_opt({ played: false }, "played", true), false)
    q = PlexApi_sizeQuery(30)
    eq(t, "paging starts at zero", q["X-Plex-Container-Start"], "0")
    eq(t, "the page size", q["X-Plex-Container-Size"], "30")
    eq(t, "a fractional limit is floored", PlexApi_sizeQuery(7.9)["X-Plex-Container-Size"], "7")
    u = PlexApi_unsupported(invalid)
    eq(t, "an action-less request names no action", u.action, "")
    eq(t, "and is unsupported", u.unsupported, true)
    eq(t, "and not a success", u.success, false)
end sub
