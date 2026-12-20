' Off-device tests for source/utils/Http.bs, run by tests/run.js against the
' transpiled module. Only what needs no network: how an answer's body is read
' (a BOM, a 204, a refusal) and how a long id list is split for its urls.

sub main()
    t = { passed: 0, failed: 0 }

    testJsonBody(t)
    testStripBom(t)
    testIdChunks(t)
    testNormalizeServerUrl(t)
    testHttpsVariant(t)
    testWaitMs(t)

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

' A bare "host:port" from LAN discovery or a D-pad is no URL roUrlTransfer can
' POST to: http is assumed, an explicit port is kept, a trailing slash goes.
sub testNormalizeServerUrl(t as object)
    eq(t, "bare host", Http_normalizeServerUrl("jelly.lan"), "http://jelly.lan")
    eq(t, "host and port keep the port", Http_normalizeServerUrl("jelly.lan:9096"), "http://jelly.lan:9096")
    eq(t, "http kept", Http_normalizeServerUrl("http://jelly.lan:8096"), "http://jelly.lan:8096")
    eq(t, "https kept", Http_normalizeServerUrl("https://jelly.example.com"), "https://jelly.example.com")
    eq(t, "scheme is case-insensitive", Http_normalizeServerUrl("HTTPS://Jelly.lan"), "HTTPS://Jelly.lan")
    eq(t, "trailing slash dropped", Http_normalizeServerUrl("http://jelly.lan/"), "http://jelly.lan")
    eq(t, "padding trimmed", Http_normalizeServerUrl("  jelly.lan  "), "http://jelly.lan")
    eq(t, "empty stays empty", Http_normalizeServerUrl(""), "")
    eq(t, "only spaces is empty", Http_normalizeServerUrl("   "), "")
    eq(t, "a path is left alone", Http_normalizeServerUrl("jelly.lan/jf"), "http://jelly.lan/jf")
    eq(t, "an address is not given a port", Http_normalizeServerUrl("192.0.2.10"), "http://192.0.2.10")
end sub

' Only the scheme changes: the port belongs to the host, never swapped for 443.
sub testHttpsVariant(t as object)
    eq(t, "http to https", Http_httpsVariant("http://jelly.lan"), "https://jelly.lan")
    eq(t, "port kept", Http_httpsVariant("http://jelly.lan:9096"), "https://jelly.lan:9096")
    eq(t, "uppercase scheme", Http_httpsVariant("HTTP://jelly.lan"), "https://jelly.lan")
    eq(t, "https has no variant", Http_httpsVariant("https://jelly.lan"), "")
    eq(t, "empty has none", Http_httpsVariant(""), "")
    eq(t, "no scheme has none", Http_httpsVariant("jelly.lan"), "")
end sub

' An explicit budget wins, then the request's own, else 30 s.
sub testWaitMs(t as object)
    m.httpTimeoutMs = invalid
    eq(t, "default", Http_waitMs(0), 30000)
    eq(t, "explicit", Http_waitMs(12000), 12000)
    m.httpTimeoutMs = 5000
    eq(t, "the request's own", Http_waitMs(0), 5000)
    eq(t, "explicit beats the request's", Http_waitMs(12000), 12000)
    m.httpTimeoutMs = 0
    eq(t, "zero is not given", Http_waitMs(0), 30000)
    m.httpTimeoutMs = invalid
end sub
