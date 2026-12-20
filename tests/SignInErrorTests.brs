' Off-device tests for source/utils/SignInError.bs: the sentence a failed
' sign-in shows, from the transfer layer's code and reason. The wording is
' shared with the Apple and Android clients.

sub main()
    t = { passed: 0, failed: 0 }

    testAnswered(t)
    testTimeout(t)
    testConnect(t)
    testTls(t)
    testUnnamed(t)
    testAuthenticate(t)
    testSecureUpgrade(t)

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

sub testAnswered(t as object)
    eq(t, "a 200 has no transport sentence", SignInError_transport(200, ""), "")
    eq(t, "a 500 leaves the caller's wording", SignInError_transport(500, "x"), "")
end sub

sub testTimeout(t as object)
    eq(t, "our own wait expired", SignInError_transport(0, ""), SignInError_timeoutMessage())
    eq(t, "libcurl's clock (28)", SignInError_transport(-28, ""), SignInError_timeoutMessage())
    eq(t, "the sentence names 12 seconds", Instr(1, SignInError_timeoutMessage(), "12 seconds") > 0, true)
end sub

sub testConnect(t as object)
    eq(t, "can't resolve the host (6)", SignInError_transport(-6, ""), SignInError_unreachableMessage())
    eq(t, "can't resolve the proxy (5)", SignInError_transport(-5, ""), SignInError_unreachableMessage())
    eq(t, "refused, by the reason", SignInError_transport(-7, "Connection refused"), SignInError_refusedMessage())
    eq(t, "refused is case-insensitive", SignInError_transport(-7, "CONNECTION REFUSED"), SignInError_refusedMessage())
    eq(t, "no route", SignInError_transport(-7, "No route to host"), SignInError_unreachableMessage())
    eq(t, "connect with no reason is unreachable", SignInError_transport(-7, ""), SignInError_unreachableMessage())
    eq(t, "the two differ", SignInError_refusedMessage() <> SignInError_unreachableMessage(), true)
end sub

sub testTls(t as object)
    for each c in [35, 51, 53, 54, 58, 59, 60, 64, 66, 77, 80, 82, 83, 90, 91]
        eq(t, "tls code " + c.toStr(), SignInError_transport(-c, ""), SignInError_tlsMessage())
    end for
    eq(t, "a certificate reason under a generic code", SignInError_transport(-56, "SSL certificate problem"), SignInError_tlsMessage())
    eq(t, "an SSL read drop is not a certificate failure", SignInError_transport(-56, "SSL read: connection reset"), "")
end sub

sub testUnnamed(t as object)
    eq(t, "an unknown libcurl code", SignInError_transport(-99, ""), "")
    eq(t, "a reset", SignInError_transport(-56, "Connection reset by peer"), "")
end sub

sub testAuthenticate(t as object)
    eq(t, "401 is the credentials", SignInError_authenticate(401, ""), "Wrong username or password.")
    eq(t, "403 is not named", SignInError_authenticate(403, ""), "")
    eq(t, "an outage falls through to transport", SignInError_authenticate(0, ""), SignInError_timeoutMessage())
    eq(t, "a refusal falls through", SignInError_authenticate(-7, "Connection refused"), SignInError_refusedMessage())
end sub

' The address typed without a scheme is probed over http; https is tried
' after, either to confirm http reached the server (verify) or because http
' got a wrong answer (fallback). A timeout is not retried.
sub testSecureUpgrade(t as object)
    eq(t, "http answered: verify over https", SignInError_secureProbe(true, 200), "verify")
    eq(t, "http answered wrongly: try https", SignInError_secureProbe(false, 400), "fallback")
    eq(t, "a refusal from the server: try https", SignInError_secureProbe(false, 502), "fallback")
    eq(t, "a timeout is not retried", SignInError_secureProbe(false, 0), "")
    eq(t, "a transfer that never started still tries https", SignInError_secureProbe(false, -1), "fallback")

    eq(t, "verify: the same server switches", SignInError_acceptsSecure("verify", true, "abc", "abc"), true)
    eq(t, "verify: another server never does", SignInError_acceptsSecure("verify", true, "abc", "xyz"), false)
    eq(t, "verify: https failing keeps http", SignInError_acceptsSecure("verify", false, "abc", "abc"), false)
    eq(t, "verify: no Id to compare keeps http", SignInError_acceptsSecure("verify", true, "", ""), false)
    eq(t, "fallback: any answering server switches", SignInError_acceptsSecure("fallback", true, "", "xyz"), true)
    eq(t, "fallback: https failing too stays", SignInError_acceptsSecure("fallback", false, "", ""), false)
    eq(t, "no mode never switches", SignInError_acceptsSecure("", true, "abc", "abc"), false)
end sub
