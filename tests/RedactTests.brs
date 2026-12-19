' Off-device tests for source/utils/Redact.bs: debug prints of stream urls
' and player errors never carry the session token. Tokens are made up.

sub main()
    t = { passed: 0, failed: 0 }

    testJellyfin(t)
    testPlex(t)
    testLeavesTheRest(t)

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

sub testJellyfin(t as object)
    eq(t, "stream url", Redact_secrets("https://jf.example.com/Videos/1/stream.mkv?Static=true&api_key=abc123&DeviceId=d"), "https://jf.example.com/Videos/1/stream.mkv?Static=true&api_key=***&DeviceId=d")
    eq(t, "first parameter", Redact_secrets("https://jf.example.com/a.jpg?api_key=abc123"), "https://jf.example.com/a.jpg?api_key=***")
    eq(t, "any case", Redact_secrets("https://jf.example.com/a?API_KEY=abc123"), "https://jf.example.com/a?API_KEY=***")
    eq(t, "ApiKey", Redact_secrets("https://jf.example.com/a?ApiKey=abc123&x=1"), "https://jf.example.com/a?ApiKey=***&x=1")
    eq(t, "inside a json dump", Redact_secrets("{""url"":""http://jf.example.com/s?api_key=abc123""}"), "{""url"":""http://jf.example.com/s?api_key=***""}")
    eq(t, "twice", Redact_secrets("a?api_key=1 b?api_key=2"), "a?api_key=*** b?api_key=***")
    eq(t, "websocket", Redact_secrets("wss://jf.example.com/socket?api_key=abc&deviceId=d"), "wss://jf.example.com/socket?api_key=***&deviceId=d")
end sub

sub testPlex(t as object)
    eq(t, "plex part", Redact_secrets("http://203.0.113.5:32400/library/parts/1/file.mkv?X-Plex-Token=tok"), "http://203.0.113.5:32400/library/parts/1/file.mkv?X-Plex-Token=***")
    eq(t, "plex transcode", Redact_secrets("https://p.example.com/start.m3u8?a=1&X-Plex-Token=tok&b=2"), "https://p.example.com/start.m3u8?a=1&X-Plex-Token=***&b=2")
    eq(t, "access_token", Redact_secrets("https://x.example.com/?access_token=tok"), "https://x.example.com/?access_token=***")
end sub

sub testLeavesTheRest(t as object)
    eq(t, "no token", Redact_secrets("https://jf.example.com/Items?UserId=u"), "https://jf.example.com/Items?UserId=u")
    eq(t, "name inside another name", Redact_secrets("https://jf.example.com/a?mytoken=keep"), "https://jf.example.com/a?mytoken=keep")
    eq(t, "empty value", Redact_secrets("https://jf.example.com/a?api_key=&b=1"), "https://jf.example.com/a?api_key=&b=1")
    eq(t, "plain text", Redact_secrets("stream failed"), "stream failed")
    eq(t, "not a string", Redact_secrets(invalid), "")
end sub
