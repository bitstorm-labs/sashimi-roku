' Off-device tests for source/utils/ServerSwitch.bs (Switch Server's "More
' Plex servers"): which of the Plex account's servers are new, their labels,
' the dialog's rows, when plex.tv is asked and whose answer is kept. Vectors
' follow Apple's SashimiTests/Plex/ServerSwitcherTests.swift.

sub main()
    t = { passed: 0, failed: 0 }

    testUnsaved(t)
    testChoiceLabels(t)
    testDialogRows(t)
    testCachedFor(t)
    testShouldAsk(t)
    testAfterAnswer(t)
    testEntryFor(t)
    testBackgroundRequest(t)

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

function choice(machineId as string, name as string, owner = "" as string, owned = false as boolean, online = true as boolean) as object
    return { name: name, machineId: machineId, accessToken: "tok-" + machineId, owned: owned, ownerName: owner, online: online, connections: [{ uri: "https://" + machineId + ".example", local: false, relay: false }] }
end function

function savedPlex(id as string, machineId as string, accountId = "acct" as string) as object
    return { id: id, kind: "plex", name: "Library", machineId: machineId, userId: accountId, userName: "plex-user" }
end function

function ids(list as object) as string
    out = []
    for each c in list
        out.push(c.machineId)
    end for
    return out.Join(",")
end function

sub testUnsaved(t as object)
    saved = [
        savedPlex("p1", "m1")
        savedPlex("p2", "m2", "someone-else")
        ' A Jellyfin entry whose user id happens to match a machine id.
        { id: "jf", url: "https://media.example", userId: "m3", userName: "viewer" }
    ]
    choices = [choice("m1", "A"), choice("m2", "B"), choice("m3", "C")]
    eq(t, "saved for this account is left out", ids(ServerSwitch_unsaved(choices, saved, "acct")), "m2,m3")
    eq(t, "nothing saved", ids(ServerSwitch_unsaved(choices, [], "acct")), "m1,m2,m3")
    eq(t, "no answer", ServerSwitch_unsaved(invalid, saved, "acct").count(), 0)
    eq(t, "no saved list", ids(ServerSwitch_unsaved(choices, invalid, "acct")), "m1,m2,m3")
end sub

sub testChoiceLabels(t as object)
    dot = " " + Chr(183) + " "
    eq(t, "shared names the sharer", ServerSwitch_choiceLabel(choice("m1", "Movies", "friend")), "Movies" + dot + "friend")
    eq(t, "offline", ServerSwitch_choiceLabel(choice("m2", "Away", "friend", false, false)), "Away" + dot + "friend (offline)")
    eq(t, "owned", ServerSwitch_choiceLabel(choice("m3", "Home", "", true)), "Home" + dot + "Your server")
    eq(t, "no owner name", ServerSwitch_choiceLabel(choice("m4", "Odd")), "Odd")
    eq(t, "heading is neutral", ServerSwitch_morePlexServers(), "More Plex servers")
end sub

sub testDialogRows(t as object)
    saved = [{ id: "a", url: "https://media.example", userName: "viewer" }, savedPlex("p1", "m1")]
    rows = ServerSwitch_dialogRows(saved, "a", [choice("m2", "New", "friend")])
    kinds = []
    for each r in rows
        kinds.push(r.kind)
    end for
    eq(t, "row kinds", kinds.Join(","), "saved,saved,heading,plex,add,cancel")
    eq(t, "active marked", Right(rows[0].label, 8), "(active)")
    eq(t, "saved id", rows[1].id, "p1")
    eq(t, "heading", rows[2].label, Chr(9472) + " More Plex servers " + Chr(9472))
    eq(t, "choice row", rows[3].choice.machineId, "m2")
    eq(t, "add", rows[4].label, "+ Add Server")
    eq(t, "cancel last", rows[5].label, "Cancel")
    ' Nothing new: no heading, exactly the dialog it always was.
    plain = ServerSwitch_dialogRows(saved, "a", [])
    kinds = []
    for each r in plain
        kinds.push(r.kind)
    end for
    eq(t, "no heading without choices", kinds.Join(","), "saved,saved,add,cancel")
end sub

sub testCachedFor(t as object)
    cache = { accountId: "acct", choices: [choice("m1", "A")], answeredAt: 100 }
    eq(t, "this account's", ServerSwitch_cachedFor(cache, "acct", true).count(), 1)
    eq(t, "never another account's", ServerSwitch_cachedFor(cache, "other", true).count(), 0)
    eq(t, "signed out shows none", ServerSwitch_cachedFor(cache, "acct", false).count(), 0)
    eq(t, "no account id", ServerSwitch_cachedFor(cache, "", true).count(), 0)
    eq(t, "no cache", ServerSwitch_cachedFor(invalid, "acct", true).count(), 0)
end sub

sub testShouldAsk(t as object)
    eq(t, "no sign-in, no call", ServerSwitch_shouldAsk(invalid, "", false, 0, true), false)
    eq(t, "first time", ServerSwitch_shouldAsk(invalid, "acct", true, 0, false), true)
    fresh = { accountId: "acct", choices: [], answeredAt: 1000 }
    eq(t, "fresh answer is reused", ServerSwitch_shouldAsk(fresh, "acct", true, 1059, false), false)
    eq(t, "a minute later asks", ServerSwitch_shouldAsk(fresh, "acct", true, 1060, false), true)
    eq(t, "opening asks again", ServerSwitch_shouldAsk(fresh, "acct", true, 1001, true), true)
    eq(t, "another account asks", ServerSwitch_shouldAsk(fresh, "other", true, 1001, false), true)
    failed = { accountId: "acct", choices: [], failedAt: 1000 }
    eq(t, "failure backs off", ServerSwitch_shouldAsk(failed, "acct", true, 1029, true), false)
    eq(t, "after 30 s asks", ServerSwitch_shouldAsk(failed, "acct", true, 1030, false), true)
end sub

sub testAfterAnswer(t as object)
    ok = { success: true, servers: [choice("m1", "A")], accountId: "acct" }
    c = ServerSwitch_afterAnswer(ok, "acct", "acct", 500)
    eq(t, "kept", c.choices.count(), 1)
    eq(t, "stamped", c.answeredAt, 500)
    gone = ServerSwitch_afterAnswer(ok, "acct", "", 500)
    eq(t, "signed out meanwhile shows none", ServerSwitch_cachedFor(gone, "acct", true).count(), 0)
    other = ServerSwitch_afterAnswer(ok, "acct", "other", 500)
    eq(t, "another account meanwhile shows none", ServerSwitch_cachedFor(other, "other", true).count(), 0)
    bad = ServerSwitch_afterAnswer({ success: false }, "acct", "acct", 700)
    eq(t, "failure shows no rows", bad.choices.count(), 0)
    eq(t, "failure stamped", bad.failedAt, 700)
    eq(t, "failure backs off", ServerSwitch_shouldAsk(bad, "acct", true, 710, true), false)
    ' plex.tv refusing the token in the background: no rows, nothing else.
    refused = ServerSwitch_afterAnswer({ success: false, unauthorized: true }, "acct", "acct", 800)
    eq(t, "refused token shows no rows", ServerSwitch_cachedFor(refused, "acct", true).count(), 0)
        eq(t, "answer's own account", ServerSwitch_answerAccount({ accountId: "filled" }, ""), "filled")
    eq(t, "asked-for account", ServerSwitch_answerAccount({ success: false }, "acct"), "acct")
end sub

sub testEntryFor(t as object)
    c = choice("m9", "New", "friend")
    e = ServerSwitch_entryFor(c, "https://m9.example")
    eq(t, "machine id", e.machineId, "m9")
    eq(t, "server token", e.token, "tok-m9")
    eq(t, "access token", e.accessToken, "tok-m9")
    eq(t, "uri", e.uri, "https://m9.example")
    eq(t, "owner", e.ownerName, "friend")
    eq(t, "connections kept", e.connections.count(), 1)
    eq(t, "unreachable copy", ServerSwitch_couldntReachText("New"), "Couldn't reach New. Check that it's on and try again.")
end sub

' The switcher's own request reaches PlexApi.tvResources as a background
' fetch, so plex.tv refusing the token there keeps the Plex sign-in.
sub testBackgroundRequest(t as object)
    req = ServerSwitch_resourcesRequest()
    eq(t, "asks for the account's servers", req.action, "plexResources")
    eq(t, "marked background", PlexTv_requestIsBackground(req), true)
    eq(t, "a refused token keeps the sign-in", PlexTv_clearsSignIn(401, PlexTv_requestIsBackground(req)), false)
    eq(t, "a 403 keeps it too", PlexTv_clearsSignIn(403, PlexTv_requestIsBackground(req)), false)
    ' The sign-in pick list's request (PlexSignInScreen) is not background.
    signIn = { action: "plexResources", timeoutMs: 15000 }
    eq(t, "sign-in request is not background", PlexTv_requestIsBackground(signIn), false)
    eq(t, "sign-in refusal clears", PlexTv_clearsSignIn(401, PlexTv_requestIsBackground(signIn)), true)
end sub
