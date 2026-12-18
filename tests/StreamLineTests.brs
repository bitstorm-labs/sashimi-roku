' Off-device tests for source/utils/StreamLine.bs: the player's stream line.

sub main()
    t = { passed: 0, failed: 0 }
    testParts(t)
    testDot(t)
    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    same = false
    if type(actual) = type(expected) then same = (actual = expected)
    if same
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

function texts(p as object) as string
    s = ""
    for each x in p
        s += x.text + "|"
    end for
    return s
end function

sub testParts(t as object)
    p = StreamLine_parts("1080p", "H264", "Transcode", "14 Mbps", "Auto · 29 Mbps")
    eq(t, "order", texts(p), "1080p H264|·|Converted|·|14 Mbps|·|Auto · 29 Mbps|")
    eq(t, "only delivery has a dot", p[2].dot, "#FF9800FF")
    eq(t, "format has no dot", p[0].dot, "")
    eq(t, "separator has no dot", p[1].dot, "")
    q = StreamLine_parts(invalid, invalid, "DirectPlay", "", invalid)
    eq(t, "sparse: just the delivery", texts(q), "Original|")
    r = StreamLine_parts("4K", "", "DirectStream", "", "")
    eq(t, "codec missing", texts(r), "4K|·|Original|")
end sub

sub testDot(t as object)
    eq(t, "direct play green", StreamLine_dotColor("DirectPlay"), "#4CAF50FF")
    eq(t, "remux yellow", StreamLine_dotColor("DirectStream"), "#FFC107FF")
    eq(t, "converted orange", StreamLine_dotColor("Transcode"), "#FF9800FF")
    eq(t, "unknown is original green", StreamLine_dotColor(invalid), "#4CAF50FF")
    eq(t, "word", StreamLine_deliveryWord("DirectStream"), "Original")
end sub
