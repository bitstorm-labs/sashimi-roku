' Off-device tests for the pure half of source/utils/Servers.bs (the
' multi-server list): upserting a login, what activating an entry writes,
' removal, the fallback pick, expiry and the administrator flag. The
' registry-backed wrappers around them need a device.

sub main()
    t = { passed: 0, failed: 0 }

    testUpsert(t)
    testActivationWrites(t)
    testWithoutServer(t)
    testPickFallback(t)
    testExpire(t)
    testMarkAdministrator(t)
    testRemoveOutcomes(t)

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

function login(url as string, userId as string, token as string) as object
    return { url: url, token: token, userId: userId, userName: "n" + userId }
end function

sub testUpsert(t as object)
    list = []
    a = Servers_upsertLogin(list, login("http://a", "u1", "t1"), "id1")
    eq(t, "new login is added", list.count(), 1)
    eq(t, "gets the new id", a.id, "id1")
    eq(t, "named by its url", a.name, "http://a")
    Servers_upsertLogin(list, login("http://a", "u2", "t2"), "id2")
    eq(t, "another user is another entry", list.count(), 2)
    again = Servers_upsertLogin(list, login("http://a", "u1", "t9"), "id3")
    eq(t, "same url and user refreshes in place", list.count(), 2)
    eq(t, "keeps its id", again.id, "id1")
    eq(t, "takes the new token", list[0].token, "t9")
end sub

' A corrupt entry with no url used to hand Registry.write an invalid and crash.
sub testActivationWrites(t as object)
    w = Servers_activationWrites({ id: "a", url: "http://a", token: "t", userId: "u", userName: "N" })
    eq(t, "six writes", w.count(), 6)
    eq(t, "url", w[0].value, "http://a")
    eq(t, "token", w[1].value, "t")
    eq(t, "kind", w[2].value, "jellyfin")
    eq(t, "active id last", w[5].section + "." + w[5].key + "=" + w[5].value, "servers.activeId=a")

    bad = Servers_activationWrites({ id: "b" })
    allStrings = true
    for each x in bad
        if type(x.value) <> "String" and type(x.value) <> "roString" then allStrings = false
    end for
    eq(t, "a corrupt entry still writes only strings", allStrings, true)
    eq(t, "no url is empty", bad[0].value, "")

    plex = Servers_activationWrites({ id: "p", kind: "plex", uri: "http://p:32400", accessToken: "at", token: "acct", userId: "u" })
    eq(t, "plex: its connection", plex[0].value, "http://p:32400")
    eq(t, "plex: the server's own token", plex[1].value, "at")
    eq(t, "plex: kind", plex[2].value, "plex")
    nouri = Servers_activationWrites({ id: "p", kind: "plex" })
    eq(t, "plex without a connection writes empty", nouri[0].value, "")
end sub

sub testWithoutServer(t as object)
    list = [{ id: "a" }, { id: "b" }, { id: "c" }]
    r = Servers_withoutServer(list, "b")
    eq(t, "two remain", r.remaining.count(), 2)
    eq(t, "order kept", r.remaining[0].id + r.remaining[1].id, "ac")
    eq(t, "the removed one", r.removed.id, "b")
    u = Servers_withoutServer(list, "zz")
    eq(t, "unknown id removes nothing", u.remaining.count(), 3)
    eq(t, "and reports none", u.removed = invalid, true)
end sub

sub testPickFallback(t as object)
    list = [{ id: "a", token: "" }, { id: "b", token: "tb" }, { id: "c", token: "tc" }]
    eq(t, "first with a token, not the expired first", Servers_pickFallback(list, "x").id, "b")
    eq(t, "excluded one is skipped", Servers_pickFallback(list, "b").id, "c")
    eq(t, "preferred wins when usable", Servers_pickFallback(list, "x", "c").id, "c")
    eq(t, "preferred without a token is ignored", Servers_pickFallback(list, "x", "a").id, "b")
    eq(t, "preferred that is excluded is ignored", Servers_pickFallback(list, "c", "c").id, "b")
    eq(t, "none usable", Servers_pickFallback([{ id: "a", token: "" }, { id: "n" }], "x") = invalid, true)
    eq(t, "empty list", Servers_pickFallback([], "x") = invalid, true)
end sub

sub testExpire(t as object)
    list = [{ id: "a", url: "http://a", token: "ta", userName: "N" }, { id: "b", token: "tb" }]
    Servers_expireIn(list, "a")
    eq(t, "token dropped", list[0].token, "")
    eq(t, "url kept to prefill the re-auth form", list[0].url, "http://a")
    eq(t, "user name kept", list[0].userName, "N")
    eq(t, "others untouched", list[1].token, "tb")
end sub

sub testMarkAdministrator(t as object)
    list = [{ id: "a" }, { id: "b", isAdministrator: true }]
    eq(t, "unset to false is no change", Servers_markAdministrator(list, "a", false), false)
    eq(t, "unset to true changes", Servers_markAdministrator(list, "a", true), true)
    eq(t, "stored", list[0].isAdministrator, true)
    eq(t, "same again is no change", Servers_markAdministrator(list, "a", true), false)
    eq(t, "true to false changes", Servers_markAdministrator(list, "b", false), true)
    eq(t, "unknown id no change", Servers_markAdministrator(list, "zz", true), false)
end sub

' Removing a saved login: whether to sign the Roku out on the server, and what
' the settings screen does afterwards.
sub testRemoveOutcomes(t as object)
    eq(t, "a jellyfin login is signed out", Servers_shouldLogoutOnRemove({ id: "a", url: "http://a", token: "t" }), true)
    eq(t, "an expired one has no token to revoke", Servers_shouldLogoutOnRemove({ id: "a", url: "http://a", token: "" }), false)
    eq(t, "a corrupt one has no url", Servers_shouldLogoutOnRemove({ id: "a", token: "t" }), false)
    eq(t, "a plex token is the account's", Servers_shouldLogoutOnRemove({ id: "p", kind: "plex", url: "", token: "t" }), false)
    eq(t, "an unknown one", Servers_shouldLogoutOnRemove(invalid), false)
    eq(t, "the last server signs out", Servers_afterRemove(true, false), "signOut")
    eq(t, "the last server signs out even if not marked active", Servers_afterRemove(false, false), "signOut")
    eq(t, "the active one switches through m.global", Servers_afterRemove(true, true), "switch")
    eq(t, "another one stays", Servers_afterRemove(false, true), "stay")
end sub
