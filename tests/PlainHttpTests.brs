' Off-device tests for source/utils/PlainHttp.bs: which sign-in addresses
' send a Jellyfin password in the clear to a host off the local network.
' Addresses are documentation ranges and example names.

sub main()
    t = { passed: 0, failed: 0 }

    testNeedsWarning(t)
    testCopy(t)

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

sub testNeedsWarning(t as object)
    ' plain http to a host on the internet: warn
    eq(t, "public name", PlainHttp_needsWarning("http://jellyfin.example.com"), true)
    eq(t, "public name port", PlainHttp_needsWarning("http://jellyfin.example.com:8096"), true)
    eq(t, "public ip", PlainHttp_needsWarning("http://203.0.113.9:8096"), true)
    eq(t, "upper-case scheme", PlainHttp_needsWarning("HTTP://jellyfin.example.com"), true)
    eq(t, "cgnat is not local", PlainHttp_needsWarning("http://100.64.1.2:8096"), true)
    ' A leading zero may be octal to the resolver: 010 = 8, a public address.
    eq(t, "leading-zero octet is not local", PlainHttp_needsWarning("http://010.0.0.1:8096"), true)
    eq(t, "leading zero in a later octet", PlainHttp_needsWarning("http://192.168.01.5"), true)
    eq(t, "plain zero octet still local", PlainHttp_needsWarning("http://10.0.0.1"), false)
    eq(t, "172.32 is public", PlainHttp_needsWarning("http://172.32.0.1:8096"), true)
    ' The host is where the password goes, not what the address hides
    ' it behind.
    eq(t, "user info hides host", PlainHttp_needsWarning("http://u:p@jellyfin.example.com"), true)
    eq(t, "fragment .local", PlainHttp_needsWarning("http://jellyfin.example.com#.local"), true)
    eq(t, "query .local", PlainHttp_needsWarning("http://jellyfin.example.com?.local"), true)
    eq(t, "numeric address", PlainHttp_needsWarning("http://134744072:8096"), true)
    ' https anywhere: no warning
    eq(t, "https public", PlainHttp_needsWarning("https://jellyfin.example.com"), false)
    ' the local network: no warning
    eq(t, "rfc1918 192.168", PlainHttp_needsWarning("http://192.168.1.20:8096"), false)
    eq(t, "rfc1918 10", PlainHttp_needsWarning("http://10.0.0.5:8096"), false)
    eq(t, "rfc1918 172.16", PlainHttp_needsWarning("http://172.16.4.4:8096"), false)
    eq(t, "loopback", PlainHttp_needsWarning("http://127.0.0.1:8096"), false)
    eq(t, "localhost", PlainHttp_needsWarning("http://localhost:8096"), false)
    eq(t, "mdns", PlainHttp_needsWarning("http://mediabox.local:8096"), false)
    eq(t, "single label", PlainHttp_needsWarning("http://mediabox:8096"), false)
    eq(t, "link-local", PlainHttp_needsWarning("http://169.254.3.4"), false)
    eq(t, "ipv6 ula", PlainHttp_needsWarning("http://[fd00::5]:8096"), false)
    ' nothing to judge
    eq(t, "empty", PlainHttp_needsWarning(""), false)
    eq(t, "invalid", PlainHttp_needsWarning(invalid), false)
end sub

sub testCopy(t as object)
    eq(t, "title", PlainHttp_title(), "Unencrypted connection")
    eq(t, "names the address", PlainHttp_message("http://jellyfin.example.com").Instr("http://jellyfin.example.com") = 0, true)
    ' Cancel first: a reflexive OK on the dialog must not send the password.
    b = Confirm_buttons(PlainHttp_confirmLabel())
    eq(t, "cancel first", b[0], "Cancel")
    eq(t, "confirm second", b[1], "Sign In Anyway")
    ' Quick Connect sends no password, but the session it grants comes back
    ' over the same connection: its own copy, naming the address too.
    qc = PlainHttp_quickConnectMessage("http://jellyfin.example.com")
    eq(t, "quick connect names the address", qc.Instr("http://jellyfin.example.com") = 0, true)
    eq(t, "quick connect copy", qc, "http://jellyfin.example.com is not on your home network and doesn't use https, so your sign-in would travel unencrypted. Sign in anyway?")
end sub
