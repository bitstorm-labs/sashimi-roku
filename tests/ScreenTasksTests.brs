' Off-device tests for source/utils/ScreenTasks.bs, run by tests/run.js: the
' reaper finds every task a screen owns, however deep and whatever its id.
' Task nodes can't be built off-device, so the walk is checked with plain
' Rectangles standing in for them.

sub main()
    t = { passed: 0, failed: 0 }

    testFindsEveryNodeOfTheTypes(t)
    testTaskTypes(t)
    testReapDue(t)
    testAnyBusy(t)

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

' Like HomeScreen: apiTask plus rowsTask, sideTask, listsTask and seerrTask,
' one of them nested in a group; and a search task appended at run time.
sub testFindsEveryNodeOfTheTypes(t as object)
    screen = CreateObject("roSGNode", "Group")
    for each id in ["apiTask", "rowsTask", "seerrTask"]
        task(screen, id)
    end for
    inner = screen.createChild("Group")
    task(inner, "listsTask")
    task(inner.createChild("Group"), "sideTask")
    screen.createChild("Label")
    found = ScreenTasks_collect(screen, { Rectangle: true })
    ids = []
    for each n in found
        ids.push(n.id)
    end for
    ids.sort()
    eq(t, "every task", ids.join(","), "apiTask,listsTask,rowsTask,seerrTask,sideTask")
    eq(t, "nothing to reap", ScreenTasks_collect(CreateObject("roSGNode", "Group"), { Rectangle: true }).count(), 0)
    eq(t, "no screen", ScreenTasks_tasksIn(invalid).count(), 0)
end sub

sub task(parent as object, id as string)
    n = parent.createChild("Rectangle")
    n.id = id
end sub

sub testTaskTypes(t as object)
    types = ScreenTasks_taskTypes()
    for each name in ["JellyfinApi", "SeerrTask", "ServerDiscoveryTask", "SettingsSyncTask", "RemoteControlTask"]
        eq(t, name, types.DoesExist(name), true)
    end for
    eq(t, "not a widget", types.DoesExist("Group"), false)
end sub

' A retired screen's tasks are stopped only once idle, between a floor and
' a cap.
sub testReapDue(t as object)
    ' The screen's last request is set in the tick it closes: never at once.
    eq(t, "floor holds an idle task", ScreenTasks_reapDue(2, 2), false)
    eq(t, "idle after the floor", ScreenTasks_reapDue(5, 5), true)
    ' A final progress report still waiting on a slow server is let finish.
    eq(t, "busy after the floor", ScreenTasks_reapDue(5, 0), false)
    eq(t, "busy at 20 s", ScreenTasks_reapDue(20, 0), false)
    ' One idle tick may fall between an answer and the next queued request.
    eq(t, "one idle tick", ScreenTasks_reapDue(8, 1), false)
    eq(t, "went idle", ScreenTasks_reapDue(21, 2), true)
    ' A task that never goes idle (hung) is still stopped.
    eq(t, "cap", ScreenTasks_reapDue(90, 0), true)
end sub

sub testAnyBusy(t as object)
    a = CreateObject("roSGNode", "Rectangle")
    a.addFields({ busy: false })
    b = CreateObject("roSGNode", "Rectangle")
    b.addFields({ busy: false })
    plain = CreateObject("roSGNode", "Rectangle")
    eq(t, "none busy", ScreenTasks_anyBusy([a, b, plain]), false)
    b.busy = true
    eq(t, "one busy", ScreenTasks_anyBusy([a, b, plain]), true)
    eq(t, "no tasks", ScreenTasks_anyBusy([]), false)
end sub
