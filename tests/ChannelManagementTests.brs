' Off-device tests for the pure half of source/utils/ChannelManagement.bs (the
' Add to Channel menu, the management screen's lines). `call` runs on a task
' thread and is not covered here.

sub main()
    t = { passed: 0, failed: 0 }

    testErrorMessage(t)
    testTarget(t)
    testMenuSingle(t)
    testMenuScheduled(t)
    testCounts(t)
    testRemovingTakesOffAir(t)
    testLines(t)
    testNames(t)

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

sub testErrorMessage(t as object)
    eq(t, "the server's words win", ChannelManagement_errorMessage({ code: 400, detail: "Bad daypart" }, false), "Bad daypart")
    eq(t, "400", ChannelManagement_errorMessage({ code: 400 }, false), "The server didn't accept that change.")
    eq(t, "401", ChannelManagement_errorMessage({ code: 401 }, false), "Only server administrators can manage channels.")
    eq(t, "403", ChannelManagement_errorMessage({ code: 403 }, false), "Only server administrators can manage channels.")
    eq(t, "404 on the list: plugin too old", Left(ChannelManagement_errorMessage({ code: 404 }, true), 26), "This server's Channels plu")
    eq(t, "404 elsewhere: gone", Left(ChannelManagement_errorMessage({ code: 404 }, false), 17), "That channel or t")
    eq(t, "503", ChannelManagement_errorMessage({ code: 503 }, false), "The Channels plugin isn't running on the server.")
    eq(t, "timeout", ChannelManagement_errorMessage({ code: 0 }, false), "The server didn't answer in time. Try again.")
    eq(t, "anything else", ChannelManagement_errorMessage({ code: 502 }, false), "Couldn't reach the server. Try again.")
    eq(t, "an empty detail does not win", ChannelManagement_errorMessage({ code: 503, detail: "" }, false), "The Channels plugin isn't running on the server.")
end sub

sub testTarget(t as object)
    eq(t, "a series is itself", ChannelManagement_target({ Type: "Series", Id: "s1", Name: "Show" }).itemId, "s1")
    ep = ChannelManagement_target({ Type: "Episode", Id: "e1", Name: "Pilot", SeriesId: "s1", SeriesName: "Show" })
    eq(t, "an episode is its series", ep.itemId, "s1")
    eq(t, "named for the series", ep.title, "Show")
    eq(t, "a season without a series name uses its own", ChannelManagement_target({ Type: "Season", Id: "z", Name: "Season 1", SeriesId: "s1" }).title, "Season 1")
    eq(t, "an episode with no series can't air", ChannelManagement_target({ Type: "Episode", Id: "e1" }) = invalid, true)
    eq(t, "an empty series id can't air", ChannelManagement_target({ Type: "Episode", SeriesId: "" }) = invalid, true)
    eq(t, "a movie is itself", ChannelManagement_target({ Type: "Movie", Id: "m1", Name: "Film" }).itemId, "m1")
    eq(t, "a video is itself", ChannelManagement_target({ Type: "Video", Id: "v1" }).itemId, "v1")
    eq(t, "a person can't air", ChannelManagement_target({ Type: "Person", Id: "p" }) = invalid, true)
    eq(t, "no type", ChannelManagement_target({ Id: "x" }) = invalid, true)
    eq(t, "invalid", ChannelManagement_target(invalid) = invalid, true)
end sub

sub testMenuSingle(t as object)
    ch = [{ Id: "c1", Name: "Comedy" }]
    none = ChannelManagement_buildMenu(ch, [])
    eq(t, "one entry per channel", none.count(), 1)
    eq(t, "not on it", none[0].single.state, "None")
    eq(t, "no daypart named: server chooses", none[0].single.daypartIndex, -1)
    eq(t, "an unscheduled channel has no sub-list", none[0].dayparts.count(), 0)
    added = ChannelManagement_buildMenu(ch, [{ ChannelId: "c1", State: "Added", DaypartIndex: 2 }])
    eq(t, "added", added[0].single.state, "Added")
    eq(t, "removal names the daypart", added[0].single.daypartIndex, 2)
    viaRule = ChannelManagement_buildMenu(ch, [{ ChannelId: "c1", State: "ViaRule", RuleSummary: "Sci-Fi" }])
    eq(t, "via a rule", viaRule[0].single.state, "ViaRule")
    eq(t, "the rule is named", viaRule[0].single.ruleSummary, "Sci-Fi")
    both = ChannelManagement_buildMenu(ch, [{ ChannelId: "c1", State: "ViaRule", RuleSummary: "r" }, { ChannelId: "c1", State: "Added", DaypartIndex: 1 }])
    eq(t, "Added beats ViaRule", both[0].single.state, "Added")
    eq(t, "another channel's membership is ignored", ChannelManagement_buildMenu(ch, [{ ChannelId: "zz", State: "Added", DaypartIndex: 0 }])[0].single.state, "None")
    eq(t, "an unknown state reads as none", ChannelManagement_buildMenu(ch, [{ ChannelId: "c1", State: "Banned" }])[0].single.state, "None")
end sub

sub testMenuScheduled(t as object)
    ch = [{ Id: "c2", Name: "Night", IsScheduled: true, Dayparts: [{ Index: 0, Name: "Evening", RuleSummary: "Drama" }, { Index: 1, Name: "Late" }] }]
    entries = ChannelManagement_buildMenu(ch, [{ ChannelId: "c2", State: "Added", DaypartIndex: 1 }])
    eq(t, "no single toggle", entries[0].single = invalid, true)
    eq(t, "one option per daypart", entries[0].dayparts.count(), 2)
    eq(t, "the first is not added", entries[0].dayparts[0].state, "None")
    eq(t, "its rule shows", entries[0].dayparts[0].ruleSummary, "Drama")
    eq(t, "the second is added", entries[0].dayparts[1].state, "Added")
    eq(t, "summary names the added daypart", ChannelManagement_scheduledSummary(entries[0]), Chr(10003) + " Late")
    rule = ChannelManagement_buildMenu(ch, [{ ChannelId: "c2", State: "ViaRule", DaypartIndex: 0, RuleSummary: "Sci-Fi" }])
    eq(t, "a membership's rule replaces the daypart's", rule[0].dayparts[0].ruleSummary, "Sci-Fi")
    eq(t, "summary: through a rule", ChannelManagement_scheduledSummary(rule[0]), "Airs through a rule")
    eq(t, "summary: pick a daypart", Left(ChannelManagement_scheduledSummary(ChannelManagement_buildMenu(ch, [])[0]), 9), "Scheduled")
    eq(t, "(via X)", ChannelManagement_viaLabel({ ruleSummary: "Sci-Fi" }), "(via Sci-Fi)")
    eq(t, "(via a rule)", ChannelManagement_viaLabel({ ruleSummary: "" }), "(via a rule)")
end sub

sub testCounts(t as object)
    ch = { Dayparts: [{ AddedItems: [{ Id: "a" }, { Id: "b" }] }, { AddedItems: [{ Id: "c" }] }, {}] }
    eq(t, "added across dayparts", ChannelManagement_addedCount(ch), 3)
    eq(t, "no dayparts", ChannelManagement_addedCount({}), 0)
    eq(t, "no rule", ChannelManagement_hasRule(ch), false)
    eq(t, "a rule", ChannelManagement_hasRule({ Dayparts: [{ RuleSummary: "Drama" }] }), true)
    eq(t, "an empty rule is none", ChannelManagement_hasRule({ Dayparts: [{ RuleSummary: "" }] }), false)
    eq(t, "plural", ChannelManagement_managementSummary(ch), "3 titles added")
    eq(t, "singular", ChannelManagement_managementSummary({ Dayparts: [{ AddedItems: [{ Id: "a" }] }] }), "1 title added")
    sched = { IsScheduled: true, Dayparts: [{ AddedItems: [{ Id: "a" }] }] }
    eq(t, "scheduled", ChannelManagement_managementSummary(sched), "Scheduled " + Chr(183) + " 1 daypart " + Chr(183) + " 1 title added")
end sub

sub testRemovingTakesOffAir(t as object)
    one = { Dayparts: [{ Index: 0, AddedItems: [{ Id: "a", Type: "Movie" }] }] }
    eq(t, "the only title", ChannelManagement_removingTakesOffAir(one, "a", -1), true)
    eq(t, "a different title is not it", ChannelManagement_removingTakesOffAir(one, "zz", -1), false)
    two = { Dayparts: [{ Index: 0, AddedItems: [{ Id: "a", Type: "Movie" }, { Id: "b", Type: "Movie" }] }] }
    eq(t, "another title keeps it on air", ChannelManagement_removingTakesOffAir(two, "a", -1), false)
    ruled = { Dayparts: [{ Index: 0, RuleSummary: "Drama", AddedItems: [{ Id: "a", Type: "Movie" }] }] }
    eq(t, "a rule keeps it on air", ChannelManagement_removingTakesOffAir(ruled, "a", -1), false)
    series = { Dayparts: [{ Index: 0, AddedItems: [{ Id: "s", Type: "Series" }] }, { Index: 1, AddedItems: [{ Id: "s", Type: "Series" }] }] }
    eq(t, "a series removed from one daypart stays in the other", ChannelManagement_removingTakesOffAir(series, "s", 0), false)
    eq(t, "a series removed everywhere", ChannelManagement_removingTakesOffAir(series, "s", -1), true)
    film = { Dayparts: [{ Index: 0, AddedItems: [{ Id: "f", Type: "Movie" }] }, { Index: 1, AddedItems: [{ Id: "f", Type: "Movie" }] }] }
    eq(t, "a film leaves the whole channel", ChannelManagement_removingTakesOffAir(film, "f", 0), true)
end sub

sub testLines(t as object)
    eq(t, "type and year", ChannelManagement_itemDetailLine({ Type: "Series", ProductionYear: 2018 }), "Series " + Chr(183) + " 2018")
    eq(t, "an unknown type is shown as is", ChannelManagement_itemDetailLine({ Type: "BoxSet" }), "BoxSet")
    eq(t, "nothing", ChannelManagement_itemDetailLine({}), "")
    eq(t, "all day", ChannelManagement_scheduleLine({}), "All day")
    eq(t, "midnight to midnight is all day", ChannelManagement_scheduleLine({ StartMinutes: 0, EndMinutes: 0 }), "All day")
    eq(t, "evening", ChannelManagement_scheduleLine({ StartMinutes: 1080, EndMinutes: 1440 }), "18:00" + Chr(8211) + "00:00")
    eq(t, "seasonal", ChannelManagement_scheduleLine({ StartMinutes: 60, EndMinutes: 90, IsSeasonal: true }), "01:00" + Chr(8211) + "01:30 " + Chr(183) + " Seasonal")
    eq(t, "clock wraps", ChannelManagement_clock(1500), "01:00")
    eq(t, "clock negative wraps", ChannelManagement_clock(-60), "23:00")
    eq(t, "no rule line", ChannelManagement_ruleSentence({}), "")
    eq(t, "rule line", Left(ChannelManagement_ruleSentence({ RuleSummary: "Drama" }), 16), "Also airs: Drama")
end sub

sub testNames(t as object)
    eq(t, "display name", ChannelManagement_displayName("cozy-autumn"), "Cozy Autumn")
    eq(t, "initials", ChannelManagement_initials("Cozy Autumn"), "CA")
    eq(t, "initials from a key", ChannelManagement_initials("cozy-autumn"), "CA")
    eq(t, "one word", ChannelManagement_initials("Comedy"), "C")
    eq(t, "none", ChannelManagement_initials(""), "?")
    eq(t, "no logo key", ChannelManagement_logoUrl(invalid), "")
    eq(t, "empty logo key", ChannelManagement_logoUrl(""), "")
end sub
