' Off-device tests for source/utils/Http.bs, run by tests/run.js against the
' transpiled module. Only what needs no network: how an answer's body is read
' (a BOM, a 204, a refusal) and how a long id list is split for its urls.

sub main()
    t = { passed: 0, failed: 0 }

    testJsonBody(t)
    testStripBom(t)
    testIdChunks(t)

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

sub isInvalid(t as object, name as string, actual as dynamic)
    if actual = invalid
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected invalid"
    end if
end sub

' getJson used to hand a BOM-led plugin answer straight to ParseJSON, which
' refuses it: a 2xx came back invalid. send already stripped it.
sub testJsonBody(t as object)
    bom = Chr(239) + Chr(187) + Chr(191)
    r = Http_jsonBody(200, bom + "{""Items"":[1,2]}")
    eq(t, "BOM 2xx parses", type(r), "roAssociativeArray")
    if type(r) = "roAssociativeArray" then eq(t, "BOM 2xx items", r.Items.count(), 2)
    r = Http_jsonBody(200, Chr(65279) + "[1]")
    eq(t, "U+FEFF 2xx parses", type(r), "roArray")
    r = Http_jsonBody(200, "{""a"":1}")
    eq(t, "plain 2xx", r.a, 1)
    isInvalid(t, "204 never parsed", Http_jsonBody(204, ""))
    isInvalid(t, "2xx empty body", Http_jsonBody(200, ""))
    isInvalid(t, "2xx invalid body", Http_jsonBody(200, invalid))
    isInvalid(t, "404 with a body", Http_jsonBody(404, "{""detail"":""x""}"))
    isInvalid(t, "timeout", Http_jsonBody(0, ""))
    isInvalid(t, "never started", Http_jsonBody(-1, ""))
end sub

sub testStripBom(t as object)
    eq(t, "utf-8 bytes", Http_stripBom(Chr(239) + Chr(187) + Chr(191) + "{}"), "{}")
    eq(t, "one char", Http_stripBom(Chr(65279) + "{}"), "{}")
    eq(t, "none", Http_stripBom("{}"), "{}")
    eq(t, "invalid", Http_stripBom(invalid), "")
end sub

sub testIdChunks(t as object)
    eq(t, "empty", Http_idChunks([], 50).count(), 0)
    eq(t, "not a list", Http_idChunks(invalid, 50).count(), 0)
    one = Http_idChunks(["a", "b", "c"], 50)
    eq(t, "under the cap is one url", one.count(), 1)
    eq(t, "joined", one[0], "a,b,c")
    two = Http_idChunks(["a", "b", "c", "d", "e"], 2)
    eq(t, "split count", two.count(), 3)
    eq(t, "first", two[0], "a,b")
    eq(t, "second", two[1], "c,d")
    eq(t, "last", two[2], "e")
    exact = Http_idChunks(["a", "b", "c", "d"], 2)
    eq(t, "exact multiple has no empty tail", exact.count(), 2)
    ids = []
    for i = 1 to 120
        ids.push("id" + str(i).Trim())
    end for
    eq(t, "120 ids at 50", Http_idChunks(ids, 50).count(), 3)
end sub
