' Off-device tests for source/utils/Measure.bs: the clamp every measured
' capsule goes through and how a Settings row splits its width between title
' and value. (Measuring itself needs a Label node, so only a device checks
' that; these pin the arithmetic around it.)

sub main()
    t = { passed: 0, failed: 0 }

    testClamp(t)
    testSplit(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected '"; expected; "' got '"; actual; "'"
    end if
end sub

sub testClamp(t as object)
    eq(t, "text plus padding", Measure_clamp(100, 52, 0, 560), 152)
    eq(t, "a short word keeps the floor", Measure_clamp(20, 24, 62, 190), 62)
    eq(t, "a long translation stops at the cap", Measure_clamp(700, 52, 0, 560), 560)
    eq(t, "no cap", Measure_clamp(700, 52, 0, 0), 752)
    eq(t, "exactly the cap", Measure_clamp(508, 52, 0, 560), 560)
end sub

sub testSplit(t as object)
    ' 744 px of row, 24 between: 720 to share.
    s = Measure_split(200, 150, 744, 24)
    eq(t, "both fit: the title keeps its width", s.title, 200)
    eq(t, "both fit: the value takes the rest", s.value, 520)
    s = Measure_split(600, 150, 744, 24)
    eq(t, "a long title takes what the value leaves", s.title, 570)
    eq(t, "the short value keeps its width", s.value, 150)
    s = Measure_split(200, 650, 744, 24)
    eq(t, "a short title keeps its width", s.title, 200)
    eq(t, "a long value takes what the title leaves", s.value, 520)
    s = Measure_split(500, 600, 744, 24)
    eq(t, "both long: half each (title)", s.title, 360)
    eq(t, "both long: half each (value)", s.value, 360)
    s = Measure_split(0, 0, 744, 24)
    eq(t, "always fills the row", s.title + s.value, 720)
end sub
