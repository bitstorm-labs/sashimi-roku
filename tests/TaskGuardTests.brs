' Off-device tests for source/utils/TaskGuard.bs, run by tests/run.js against
' the transpiled module: a handler that throws still produces an answer for
' the screen waiting on it.

sub main()
    t = { passed: 0, failed: 0 }

    testFinishedHandlerAnswersForItself(t)
    testThrowingHandlerStillAnswers(t)
    testOddRequests(t)
    testHoldsPassword(t)
    testRestartNeverReplays(t)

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

sub fine(request as dynamic)
end sub

' The shape of the crashes the guard is for: a field a server left out.
sub throws(request as dynamic)
    missing = request.User
    print missing.Id
end sub

sub testFinishedHandlerAnswersForItself(t as object)
    eq(t, "no answer of its own", TaskGuard_call(fine, { action: "getItem" }, "oops"), invalid)
end sub

sub testThrowingHandlerStillAnswers(t as object)
    out = TaskGuard_call(throws, { action: "getCurrentUser", context: "7" }, "oops")
    eq(t, "answered", type(out), "roAssociativeArray")
    if out = invalid then return
    eq(t, "failed", out.success, false)
    eq(t, "action kept", out.action, "getCurrentUser")
    eq(t, "context kept", out.context, "7")
    eq(t, "message", out.error, "oops")
end sub

sub testOddRequests(t as object)
    eq(t, "no action", TaskGuard_call(throws, {}, "oops").action, "")
    eq(t, "not an AA", TaskGuard_call(throws, invalid, "oops").action, "")
    eq(t, "no context", TaskGuard_call(throws, { action: "x" }, "oops").context, invalid)
    eq(t, "no event, no request", TaskGuard_requestOf(invalid), invalid)
end sub

sub testHoldsPassword(t as object)
    eq(t, "sign-in request", TaskGuard_holdsPassword({ action: "authenticate", password: "pw" }), true)
    eq(t, "seerr sign-in", TaskGuard_holdsPassword({ action: "signInLocal", email: "a", password: "pw" }), true)
    eq(t, "empty password", TaskGuard_holdsPassword({ action: "authenticate", password: "" }), false)
    eq(t, "no password", TaskGuard_holdsPassword({ action: "getItem" }), false)
    eq(t, "cleared field", TaskGuard_holdsPassword(invalid), false)
end sub

' A watchdog restart clears the request field before RUN; the new thread
' must not send the stalled request again. A request written before the
' thread started (RUN and request in one tick) still runs.
sub testRestartNeverReplays(t as object)
    eq(t, "cleared to invalid", TaskGuard_startRequest(invalid), invalid)
    eq(t, "cleared to an empty assocarray", TaskGuard_startRequest({}), invalid)
    eq(t, "no action", TaskGuard_startRequest({ context: "x" }), invalid)
    eq(t, "empty action", TaskGuard_startRequest({ action: "" }), invalid)
    req = { action: "channelsMutate", op: "add" }
    eq(t, "a written request runs", TaskGuard_actionOf(TaskGuard_startRequest(req)), "channelsMutate")
end sub
