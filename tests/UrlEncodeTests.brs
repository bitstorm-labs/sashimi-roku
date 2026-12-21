' Off-device tests for source/utils/UrlEncode.bs: the percent-encoder used for
' ids that go into a url or query string (a stray "&" or "#" in a provider id
' must not change the request), and the query builders that use it.

sub main()
    t = { passed: 0, failed: 0 }

    testComponent(t)
    testBuilders(t)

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

sub testComponent(t as object)
    eq(t, "a guid is untouched", UrlEncode_component("0a1b2c3d-4e5f-6789-abcd-ef0123456789"), "0a1b2c3d-4e5f-6789-abcd-ef0123456789")
    eq(t, "unreserved marks stay", UrlEncode_component("a-b_c.d~e"), "a-b_c.d~e")
    eq(t, "ampersand", UrlEncode_component("a&b"), "a%26b")
    eq(t, "hash", UrlEncode_component("tt1#2"), "tt1%232")
    eq(t, "space, question mark, slash, equals", UrlEncode_component("a b?c/d=e"), "a%20b%3Fc%2Fd%3De")
    eq(t, "percent itself", UrlEncode_component("100%"), "100%25")
    eq(t, "two-byte utf-8", UrlEncode_component(Chr(233)), "%C3%A9")
    eq(t, "three-byte utf-8", UrlEncode_component(Chr(8364)), "%E2%82%AC")
    eq(t, "four-byte utf-8 (U+1F600)", UrlEncode_bytes(128512), "%F0%9F%98%80")
    eq(t, "empty", UrlEncode_component(""), "")
    eq(t, "invalid", UrlEncode_component(invalid), "")
    eq(t, "not a string", UrlEncode_component(5), "")
    eq(t, "list keeps its commas", UrlEncode_list("Movie,Series"), "Movie,Series")
    eq(t, "list escapes each part", UrlEncode_list("a&b,c/d"), "a%26b,c%2Fd")
    eq(t, "list of one", UrlEncode_list("0a1b2c3d"), "0a1b2c3d")
    eq(t, "empty list", UrlEncode_list(""), "")
    eq(t, "invalid list", UrlEncode_list(invalid), "")
end sub

sub testBuilders(t as object)
    q = Watchlist_detailsQuery({ type: "Movie", tmdbId: "438631", tvdbId: "", imdbId: "tt1160419" })
    eq(t, "plain ids are as before", q, "type=movie&tmdbId=438631&imdbId=tt1160419")
    q = Watchlist_detailsQuery({ type: "Movie", tmdbId: "1&type=series", tvdbId: "", imdbId: "tt1#frag" })
    eq(t, "a stray & or # cannot change the request", q, "type=movie&tmdbId=1%26type%3Dseries&imdbId=tt1%23frag")
    eq(t, "a user id with a slash cannot leave its parameter", ListsModel_prefsPath("u1/../x"), "/DisplayPreferences/sashimi-lists?userId=u1%2F..%2Fx&client=sashimi")
    eq(t, "settings sync path", SettingsSync_prefsPath("a&b"), "/DisplayPreferences/sashimi-settings?userId=a%26b&client=sashimi")
end sub
