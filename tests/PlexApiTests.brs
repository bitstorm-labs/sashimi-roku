' Off-device tests for components/tasks/PlexApi.bs. Only the part that needs
' no network: an action Plex has no handler for answers `unsupported`
' without touching a server (the handlers themselves need a device).

sub main()
    t = { passed: 0, failed: 0 }
    testUnsupported(t)
    testTvActions(t)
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
    for each action in ["getChannelGuide", "lists", "wrapped", "adminSessions", "markFavorite", "measureBandwidth", "bogus"]
        r = PlexApi_handle({ action: action })
        eq(t, action + " success", r.success, false)
        eq(t, action + " action", r.action, action)
        eq(t, action + " unsupported", r.unsupported, true)
    end for
    eq(t, "no action", PlexApi_handle({}).action, "")
end sub

sub testTvActions(t as object)
    for each action in ["plexPinStart", "plexPinCheck", "plexResources", "plexResolve"]
        eq(t, action + " is plex.tv", PlexApi_isTvAction(action), true)
    end for
    eq(t, "getItems", PlexApi_isTvAction("getItems"), false)
    eq(t, "authenticate", PlexApi_isTvAction("authenticate"), false)
    eq(t, "seerr plexStart", PlexApi_isTvAction("plexStart"), false)
    eq(t, "empty", PlexApi_isTvAction(""), false)
    eq(t, "invalid", PlexApi_isTvAction(invalid), false)
end sub
