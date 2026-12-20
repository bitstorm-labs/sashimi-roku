' Off-device tests for source/utils/ViewMode.bs: where the Video node goes for
' Normal / Zoom / Stretch, and how a stream's display aspect is read. Pure
' geometry that decides video placement for every title.

sub main()
    t = { passed: 0, failed: 0 }

    testKeys(t)
    testParseAspect(t)
    testDisplayAspect(t)
    testGeometry(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else if (type(actual) = "Float" or type(actual) = "Integer") and (type(expected) = "Float" or type(expected) = "Integer") and actual = expected
        t.passed = t.passed + 1
    else if (type(actual) = "String" or type(actual) = "roString") and (type(expected) = "String" or type(expected) = "roString") and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub


sub rect(t as object, name as string, g as object, w as integer, h as integer, x as integer, y as integer)
    eq(t, name, g.width.toStr() + "x" + g.height.toStr() + "@" + g.x.toStr() + "," + g.y.toStr(), w.toStr() + "x" + h.toStr() + "@" + x.toStr() + "," + y.toStr())
end sub

sub testKeys(t as object)
    eq(t, "zoom key", ViewMode_key(1), "zoom")
    eq(t, "stretch key", ViewMode_key(2), "stretch")
    eq(t, "normal key", ViewMode_key(0), "normal")
    eq(t, "stored zoom", ViewMode_fromKey("zoom"), 1)
    eq(t, "stored stretch", ViewMode_fromKey("stretch"), 2)
    eq(t, "unknown reads Normal", ViewMode_fromKey("cinema"), 0)
    eq(t, "invalid reads Normal", ViewMode_fromKey(invalid), 0)
    eq(t, "a number reads Normal", ViewMode_fromKey(1), 0)
    eq(t, "session pick wins", ViewMode_resolve("stretch", "zoom"), 2)
    eq(t, "empty session falls to the default", ViewMode_resolve("", "zoom"), 1)
    eq(t, "no session falls to the default", ViewMode_resolve(invalid, "zoom"), 1)
    eq(t, "nothing at all is Normal", ViewMode_resolve(invalid, invalid), 0)
end sub

sub testParseAspect(t as object)
    eq(t, "16:9", Abs(ViewMode_parseAspect("16:9") - 16 / 9) < 0.001, true)
    eq(t, "2.40:1", Abs(ViewMode_parseAspect("2.40:1") - 2.4) < 0.001, true)
    eq(t, "bare decimal", Abs(ViewMode_parseAspect("2.35") - 2.35) < 0.001, true)
    eq(t, "padded", Abs(ViewMode_parseAspect("  4:3 ") - 4 / 3) < 0.001, true)
    eq(t, "empty", ViewMode_parseAspect(""), 0)
    eq(t, "invalid", ViewMode_parseAspect(invalid), 0)
    eq(t, "a number is not text", ViewMode_parseAspect(1.78), 0)
    eq(t, "zero denominator", ViewMode_parseAspect("16:0"), 0)
    eq(t, "zero numerator", ViewMode_parseAspect("0:9"), 0)
    eq(t, "words", ViewMode_parseAspect("wide"), 0)
    eq(t, "implausibly wide", ViewMode_parseAspect("50:1"), 0)
    eq(t, "implausibly narrow", ViewMode_parseAspect("1:9"), 0)
end sub

sub testDisplayAspect(t as object)
    eq(t, "AspectRatio comes first", Abs(ViewMode_displayAspect({ AspectRatio: "16:9", Width: 720, Height: 480 }) - 16 / 9) < 0.001, true)
    eq(t, "falls back to the stored size", Abs(ViewMode_displayAspect({ Width: 1920, Height: 800 }) - 2.4) < 0.001, true)
    eq(t, "anamorphic with no ratio is unknown", ViewMode_displayAspect({ IsAnamorphic: true, Width: 720, Height: 480 }), 0)
    eq(t, "anamorphic false still uses the size", Abs(ViewMode_displayAspect({ IsAnamorphic: false, Width: 1280, Height: 720 }) - 16 / 9) < 0.001, true)
    eq(t, "anamorphic with a ratio uses it", Abs(ViewMode_displayAspect({ IsAnamorphic: true, AspectRatio: "16:9", Width: 720, Height: 480 }) - 16 / 9) < 0.001, true)
    eq(t, "an unparseable ratio falls to the size", Abs(ViewMode_displayAspect({ AspectRatio: "n/a", Width: 1280, Height: 720 }) - 16 / 9) < 0.001, true)
    eq(t, "no dimensions", ViewMode_displayAspect({}), 0)
    eq(t, "zero height", ViewMode_displayAspect({ Width: 1920, Height: 0 }), 0)
    eq(t, "invalid stream", ViewMode_displayAspect(invalid), 0)
    eq(t, "not an AA", ViewMode_displayAspect("x"), 0)
    eq(t, "implausible size", ViewMode_displayAspect({ Width: 5000, Height: 100 }), 0)
end sub

sub testGeometry(t as object)
    full = 1920
    high = 1080
    rect(t, "stretch is the screen", ViewMode_geometry(2, 2.4, full, high), 1920, 1080, 0, 0)
    rect(t, "an unknown aspect is the screen (normal)", ViewMode_geometry(0, 0, full, high), 1920, 1080, 0, 0)
    rect(t, "an unknown aspect is the screen (zoom)", ViewMode_geometry(1, 0, full, high), 1920, 1080, 0, 0)
    rect(t, "a zero screen is the screen", ViewMode_geometry(0, 2.4, 0, 0), 0, 0, 0, 0)
    rect(t, "16:9 on a 16:9 screen needs nothing (normal)", ViewMode_geometry(0, 16 / 9, full, high), 1920, 1080, 0, 0)
    rect(t, "16:9 on a 16:9 screen needs nothing (zoom)", ViewMode_geometry(1, 16 / 9, full, high), 1920, 1080, 0, 0)
    rect(t, "1.78 is the same as 16:9 within tolerance", ViewMode_geometry(1, 1.78, full, high), 1920, 1080, 0, 0)

    ' 2.4:1 scope film: Normal letterboxes, Zoom fills the height and crops the sides.
    rect(t, "normal letterboxes a wide picture", ViewMode_geometry(0, 2.4, full, high), 1920, 800, 0, 140)
    rect(t, "zoom crops a wide picture's sides", ViewMode_geometry(1, 2.4, full, high), 2592, 1080, -336, 0)
    ' 4:3: Normal pillarboxes, Zoom fills the width and crops top and bottom.
    rect(t, "normal pillarboxes a narrow picture", ViewMode_geometry(0, 4 / 3, full, high), 1440, 1080, 240, 0)
    rect(t, "zoom crops a narrow picture's top and bottom", ViewMode_geometry(1, 4 / 3, full, high), 1920, 1440, 0, -180)
    ' A 1280x720 screen scales the same shapes.
    rect(t, "normal on a 720p screen", ViewMode_geometry(0, 2.4, 1280, 720), 1280, 533, 0, 93)
    ' An odd overflow rounds the offset toward zero (one pixel more is cropped on the far side).
    rect(t, "odd overflow", ViewMode_geometry(1, 1.0, 1001, 500), 1001, 1001, 0, -250)
end sub
