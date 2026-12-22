' Shared by every suite under tests/rig (roku.js loads it with each one).

function newRig() as object
    rig = CreateObject("roTestRig")
    rig.reset()
    return rig
end function

' Compared as JSON, so 1 and 1& are the same and AAs compare by value.
sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    a = FormatJson(actual)
    e = FormatJson(expected)
    if a = e
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": got "; a; " expected "; e
    end if
end sub

sub has(t as object, name as string, text as string, part as string)
    if Instr(1, text, part) > 0
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": no "; part; " in "; text
    end if
end sub

sub hasNot(t as object, name as string, text as string, part as string)
    eq(t, name, Instr(1, text, part), 0)
end sub

sub finish(t as object)
    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

' One request through the real JellyfinApi task: its taskLoop, its routing to
' the Jellyfin or Plex handler, and the handler. Returns the response a
' screen would get. Every request it sent must have been scripted.
function ask(t as object, rig as object, request as object, task = invalid as dynamic) as object
    if task = invalid then task = newTask()
    task.request = request
    rig.run()
    eq(t, request.action + ": every request was expected", rig.unexpected(), "")
    return task.response
end function

function newTask() as object
    task = CreateObject("roSGNode", "JellyfinApi")
    task.control = "RUN"
    return task
end function

function param(url as string, name as string) as dynamic
    parts = url.Split("?")
    if parts.Count() < 2 then return invalid
    for each pair in parts[1].Split("&")
        kv = pair.Split("=")
        if kv[0] = name then return kv[1]
    end for
    return invalid
end function
