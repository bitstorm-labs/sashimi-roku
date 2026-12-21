' Off-device tests for source/utils/RatingChip.bs: which rating a library or
' Home card's chip shows, and how it is written.

sub main()
    t = { passed: 0, failed: 0 }

    testValue(t)
    testText(t)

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

sub testValue(t as object)
    eq(t, "no content", RatingChip_value(invalid, false), 0.0)
    eq(t, "no rating", RatingChip_value({}, false), 0.0)
    eq(t, "movie rating", RatingChip_value({ communityRating: 7.5 }, false), 7.5)
    eq(t, "invalid rating", RatingChip_value({ communityRating: invalid }, false), 0.0)
    episode = { communityRating: 8.25, seriesRating: 6.5 }
    eq(t, "episode shows the series' rating", RatingChip_value(episode, false), 6.5)
    eq(t, "episode ratings opted in", RatingChip_value(episode, true), 8.25)
    eq(t, "series without a rating hides the chip", RatingChip_value({ communityRating: 8.0, seriesRating: 0.0 }, false), 0.0)
    eq(t, "integer rating", RatingChip_value({ communityRating: 7 }, false), 7.0)
end sub

sub testText(t as object)
    eq(t, "one decimal", RatingChip_text(7.5), "7.5")
    eq(t, "whole number", RatingChip_text(8.0), "8.0")
    eq(t, "rounds half up", RatingChip_text(6.25), "6.3")
    eq(t, "rounds down", RatingChip_text(6.24), "6.2")
    eq(t, "rounds up to the next whole", RatingChip_text(7.96), "8.0")
    eq(t, "ten", RatingChip_text(10.0), "10.0")
end sub
