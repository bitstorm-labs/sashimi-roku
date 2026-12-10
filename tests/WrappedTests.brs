' Off-device tests for source/utils/Wrapped.bs, run by tests/run.js against
' the transpiled module (out/source/utils/Wrapped.brs). Sashimi Wrapped's wire
' parsing, when the entry shows, the Roku zone to IANA map, and the cache rules.

sub main()
    t = { passed: 0, failed: 0 }

    testFromResponseFull(t)
    testFromResponseWire(t)
    testFromResponse404(t)
    testFromResponseMalformed(t)
    testEntryRules(t)
    testIanaZone(t)
    testCache(t)
    testEntryForOtherKey(t)
    testCacheAfterFetch(t)
    testPinFirst(t)
    testHomeTile(t)
    testFormat(t)
    testCardsFull(t)
    testCardsSkipped(t)
    testCardModels(t)
    testCardShowUnmatched(t)
    testCardMovieUnmatched(t)
    testCardMissingData(t)
    testTopShowsCap(t)
    testCardGenreOnlyWithShow(t)
    testFailedCache(t)
    testClockAdvance(t)
    testClockEnds(t)
    testClockPause(t)
    testStoryLayout(t)
    testPastYearsKept(t)
    testRowYears(t)
    testYearRequestPath(t)
    testYearsAfterFetch(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else if actual = invalid and expected = invalid
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

function fullWire() as object
    return {
        year: 2026
        window: { opens: "2026-12-01", closes: "2027-01-07", open: true }
        preview: false
        eligible: true
        since: "2026-01-26"
        totalSeconds: 2840400
        episodes: 2237
        movies: 20
        showOfYear: { id: "abc", name: "Doctor Who", seconds: 252000, episodes: 214 }
        topShows: [
            { id: "abc", name: "Doctor Who", seconds: 252000 }
            { id: invalid, name: "Taskmaster", seconds: 180000 }
            { id: "def", name: "Bluey", seconds: 90000 }
        ]
        movieOfYear: { id: "m1", name: "The King's Speech", plays: 11 }
        topGenre: "Drama"
        viewerType: "night_owl"
        peakHour: 22
        biggestDay: { date: "2026-03-20", seconds: 32400 }
        longestStreakDays: 12
    }
end function

sub testFromResponseFull(t as object)
    v = Wrapped_fromResponse(200, fullWire())
    eq(t, "available", v.available, true)
    eq(t, "year", v.year, 2026)
    eq(t, "windowOpen", v.windowOpen, true)
    eq(t, "totalSeconds", v.totalSeconds, 2840400)
    eq(t, "show name", v.showOfYear.name, "Doctor Who")
    eq(t, "null id -> empty", v.topShows[1].id, "")
    eq(t, "peakHour", v.peakHour, 22)
    eq(t, "viewerType", v.viewerType, "night_owl")
end sub

sub testFromResponseWire(t as object)  ' real JSON, floats
    v = Wrapped_fromResponse(200, ParseJSON("{""year"":2026,""window"":{""open"":true},""eligible"":true,""totalSeconds"":2840400.0,""showOfYear"":null,""peakHour"":null,""topShows"":[]}"))
    eq(t, "float seconds", v.totalSeconds, 2840400)
    eq(t, "null show", v.showOfYear, invalid)
    eq(t, "null peakHour", v.peakHour, -1)
end sub

sub testFromResponse404(t as object)
    v = Wrapped_fromResponse(404, invalid)
    eq(t, "404 unavailable", v.available, false)
    eq(t, "404 not failed", v.failed, false)
    eq(t, "404 no entry", Wrapped_showsEntry(v), false)
end sub

sub testFromResponseMalformed(t as object)
    eq(t, "500 failed", Wrapped_fromResponse(500, invalid).failed, true)
    eq(t, "array body failed", Wrapped_fromResponse(200, []).failed, true)
    e = Wrapped_fromResponse(200, {})
    eq(t, "empty AA no entry", Wrapped_showsEntry(e), false)
    eq(t, "empty AA topShows", e.topShows.count(), 0)
    eq(t, "topShows not array", Wrapped_fromResponse(200, { topShows: "x" }).topShows.count(), 0)
end sub

sub testEntryRules(t as object)
    eq(t, "open+eligible", Wrapped_showsEntry(Wrapped_fromResponse(200, fullWire())), true)
    closed = fullWire() : closed.window.open = false
    eq(t, "closed", Wrapped_showsEntry(Wrapped_fromResponse(200, closed)), false)
    thin = fullWire() : thin.eligible = false
    eq(t, "not eligible", Wrapped_showsEntry(Wrapped_fromResponse(200, thin)), false)
    eq(t, "invalid view", Wrapped_showsEntry(invalid), false)
    v = Wrapped_fromResponse(200, fullWire())
    eq(t, "banner shown", Wrapped_showsBanner(v, false), true)
    eq(t, "banner dismissed", Wrapped_showsBanner(v, true), false)
    eq(t, "dismiss key", Wrapped_dismissKey(2026), "dismissed_2026")
end sub

sub testIanaZone(t as object)
    eq(t, "US/Mountain", Wrapped_ianaZone("US/Mountain"), "America/Denver")
    eq(t, "Canada/Central Standard", Wrapped_ianaZone("Canada/Central Standard"), "America/Regina")
    eq(t, "Europe/United Kingdom", Wrapped_ianaZone("Europe/United Kingdom"), "Europe/London")
    eq(t, "IANA passes through", Wrapped_ianaZone("Asia/Tokyo"), "Asia/Tokyo")
    eq(t, "unknown omitted", Wrapped_ianaZone("Other"), "")
    eq(t, "spaces omitted", Wrapped_ianaZone("Mars/Olympus Mons"), "")
    eq(t, "invalid omitted", Wrapped_ianaZone(invalid), "")
    eq(t, "path with tz", Wrapped_requestPath("America/Denver"), "/SashimiLists/Wrapped?tz=America%2FDenver")
    eq(t, "path without tz", Wrapped_requestPath(""), "/SashimiLists/Wrapped")
end sub

sub testCache(t as object)
    v = Wrapped_fromResponse(200, fullWire())
    c = { key: "s|u1", fetchedAt: 1000, view: v }
    eq(t, "fresh", Wrapped_needsFetch(c, "s|u1", 2799), false)
    eq(t, "stale", Wrapped_needsFetch(c, "s|u1", 2800), true)
    eq(t, "other key", Wrapped_needsFetch(c, "s|u2", 1001), true)
    eq(t, "no cache", Wrapped_needsFetch(invalid, "s|u1", 1001), true)
    failed = { key: "s|u1", fetchedAt: 1000, view: Wrapped_fromResponse(500, invalid) }
    eq(t, "failed held 5 min", Wrapped_needsFetch(failed, "s|u1", 1299), false)
    eq(t, "failed refetches after 5 min", Wrapped_needsFetch(failed, "s|u1", 1300), true)
    eq(t, "cache key", Wrapped_cacheKey("s", "u1"), "s|u1")
end sub

sub testEntryForOtherKey(t as object)
    c = { key: "s|u1", fetchedAt: 1000, view: Wrapped_fromResponse(200, fullWire()) }
    eq(t, "own key", Wrapped_entryFor(c, "s|u1") <> invalid, true)
    eq(t, "other user never sees it", Wrapped_entryFor(c, "s|u2"), invalid)
    eq(t, "other server never sees it", Wrapped_entryFor(c, "t|u1"), invalid)
end sub

' Home's answer handler: a reply for another server or user (a switch while
' the request was out) is dropped, and a 404 is cached (the plugin stays
' missing for 30 minutes, not one request per refresh).
sub testCacheAfterFetch(t as object)
    ok = Wrapped_fromResponse(200, fullWire())
    c = Wrapped_cacheAfterFetch({ key: "s|u1", view: ok }, "s|u1", 5000)
    eq(t, "fetch cached key", c.key, "s|u1")
    eq(t, "fetch cached at", c.fetchedAt, 5000)
    eq(t, "fetch cached view", c.view.year, 2026)
    eq(t, "fetch then fresh", Wrapped_needsFetch(c, "s|u1", 5001), false)
    eq(t, "stale key dropped", Wrapped_cacheAfterFetch({ key: "s|u1", view: ok }, "s|u2", 5000), invalid)
    eq(t, "no view not cached", Wrapped_cacheAfterFetch({ key: "s|u1", view: invalid }, "s|u1", 5000), invalid)
    eq(t, "no response", Wrapped_cacheAfterFetch(invalid, "s|u1", 5000), invalid)
    miss = Wrapped_cacheAfterFetch({ key: "s|u1", view: Wrapped_fromResponse(404, invalid) }, "s|u1", 5000)
    eq(t, "404 cached", miss <> invalid, true)
    eq(t, "404 hides", Wrapped_entryFor(miss, "s|u1"), invalid)
    ' m.global.wrapped is an assocarray field: it starts as {}, not invalid.
    eq(t, "empty global fetches", Wrapped_needsFetch({}, "s|u1", 5000), true)
    eq(t, "empty global no entry", Wrapped_entryFor({}, "s|u1"), invalid)
end sub

sub testPinFirst(t as object)
    eq(t, "pinned", Wrapped_pinFirst(["cw", "lib1", "wrapped", "requests"]).join(","), "wrapped,cw,lib1,requests")
    eq(t, "absent unchanged", Wrapped_pinFirst(["cw", "lib1"]).join(","), "cw,lib1")
    eq(t, "pinned once", Wrapped_pinFirst(["wrapped"]).join(","), "wrapped")
end sub

sub testHomeTile(t as object)
    eq(t, "tile title", Wrapped_tileTitle(2026), "Your 2026, wrapped")
    eq(t, "settings title", Wrapped_settingsTitle(2026), "Your 2026 Wrapped")
    eq(t, "tile caption", Wrapped_TILE_CAPTION(), "See your year on Sashimi")
    eq(t, "hide label", Wrapped_HIDE_LABEL(), "Hide Wrapped")
    eq(t, "tile options", Wrapped_optionsButtons().join(","), "Hide Wrapped,Refresh")
    eq(t, "dismissed key", Wrapped_dismissKey(2026), "dismissed_2026")
end sub

sub testFormat(t as object)
    eq(t, "thousands", Wrapped_thousands(2237), "2,237")
    eq(t, "thousands small", Wrapped_thousands(999), "999")
    eq(t, "thousands million", Wrapped_thousands(1000000), "1,000,000")
    eq(t, "hours mockup", Wrapped_hours(2840400), "789 hours")
    eq(t, "hours one", Wrapped_hours(3600), "1 hour")
    eq(t, "hours rounds half up", Wrapped_hours(5400), "2 hours")
    eq(t, "hours separator", Wrapped_hours(4500000), "1,250 hours")
    eq(t, "under an hour", Wrapped_hours(1800), "30 minutes")
    eq(t, "one minute", Wrapped_hours(60), "1 minute")
    eq(t, "days mockup", Wrapped_daysLine(2840400), "That's 33 days of watching")
    eq(t, "one day", Wrapped_daysLine(86400), "That's 1 day of watching")
    eq(t, "under a day", Wrapped_daysLine(86399), "")
    eq(t, "count mockup", Wrapped_countLine(2237, 20), "2,237 episodes, plus 20 movies")
    eq(t, "count singular", Wrapped_countLine(1, 1), "1 episode, plus 1 movie")
    eq(t, "episodes only", Wrapped_countLine(5, 0), "5 episodes")
    eq(t, "movies only", Wrapped_countLine(0, 3), "3 movies")
    eq(t, "count none", Wrapped_countLine(0, 0), "")
    eq(t, "short hours", Wrapped_shortHours(252000), "70 h")
    eq(t, "short minutes", Wrapped_shortHours(2400), "40 min")
    eq(t, "short floor 1 min", Wrapped_shortHours(20), "1 min")
    dot = chr(183)
    eq(t, "show line", Wrapped_showLine(252000, 214), "70 h " + dot + " 214 episodes")
    eq(t, "show line one ep", Wrapped_showLine(252000, 1), "70 h " + dot + " 1 episode")
    eq(t, "show line no eps", Wrapped_showLine(252000, 0), "70 h")
    eq(t, "plays", Wrapped_playsLine(11), "Watched 11 times")
    eq(t, "plays once", Wrapped_playsLine(1), "Watched once")
    eq(t, "early_bird", Wrapped_viewerLabel("early_bird"), "Early bird")
    eq(t, "daytime", Wrapped_viewerLabel("daytime"), "Daytime viewer")
    eq(t, "prime_time", Wrapped_viewerLabel("prime_time"), "Prime-time viewer")
    eq(t, "night_owl", Wrapped_viewerLabel("night_owl"), "Night owl")
    eq(t, "unknown type", Wrapped_viewerLabel("vampire"), "")
    eq(t, "10 PM", Wrapped_hourOfDay(22, false), "10 PM")
    eq(t, "midnight", Wrapped_hourOfDay(0, false), "12 AM")
    eq(t, "noon", Wrapped_hourOfDay(12, false), "12 PM")
    eq(t, "24h", Wrapped_hourOfDay(22, true), "22:00")
    eq(t, "24h pad", Wrapped_hourOfDay(7, true), "07:00")
    eq(t, "monthDay", Wrapped_monthDay("2026-01-26"), "Jan 26")
    eq(t, "monthDay no pad", Wrapped_monthDay("2026-12-05"), "Dec 5")
    eq(t, "monthDay bad", Wrapped_monthDay("soon"), "")
    eq(t, "since", Wrapped_sinceLine("2026-01-26"), "Since Jan 26")
    eq(t, "since empty", Wrapped_sinceLine(""), "")
    eq(t, "streak", Wrapped_streak(12), "12 days")
    eq(t, "streak one", Wrapped_streak(1), "1 day")
end sub

function statsText(stats as object) as string
    parts = []
    for each s in stats
        parts.push(s.label + "=" + s.value)
    end for
    return parts.join("|")
end function

sub testCardsFull(t as object)
    eq(t, "full", Wrapped_cards(Wrapped_fromResponse(200, fullWire())).join(","), "intro,time,count,showOfYear,topShows,movies,habits,summary")
end sub

sub testCardsSkipped(t as object)
    w = fullWire() : w.showOfYear = invalid : w.topShows = [] : w.topGenre = invalid
    eq(t, "no shows: movie in slot 4, no genre card", Wrapped_cards(Wrapped_fromResponse(200, w)).join(","), "intro,time,count,movieOfYear,habits,summary")
    w = fullWire() : w.showOfYear = invalid : w.topShows = []
    eq(t, "no shows with genre", Wrapped_cards(Wrapped_fromResponse(200, w)).join(","), "intro,time,count,movieOfYear,movies,habits,summary")
    w = fullWire() : w.movieOfYear = invalid : w.movies = 0 : w.topGenre = invalid
    eq(t, "no movies", Wrapped_cards(Wrapped_fromResponse(200, w)).join(","), "intro,time,count,showOfYear,topShows,habits,summary")
    w = fullWire() : w.topShows = [w.topShows[0]]
    eq(t, "one top show: no list", Wrapped_cards(Wrapped_fromResponse(200, w)).join(","), "intro,time,count,showOfYear,movies,habits,summary")
    w = fullWire() : w.viewerType = invalid : w.biggestDay = invalid : w.longestStreakDays = 1
    eq(t, "no habits", Wrapped_cards(Wrapped_fromResponse(200, w)).join(","), "intro,time,count,showOfYear,topShows,movies,summary")
    w = fullWire() : w.episodes = 0 : w.movies = 0
    eq(t, "no count", Wrapped_cards(Wrapped_fromResponse(200, w)).join(","), "intro,time,showOfYear,topShows,movies,habits,summary")
end sub

sub testCardModels(t as object)
    v = Wrapped_fromResponse(200, fullWire())
    c = Wrapped_cardModel(v, "intro", false)
    eq(t, "intro headline", c.headline, "Your 2026, wrapped")
    eq(t, "intro since", c.lines[0], "Since Jan 26")
    eq(t, "intro bg", c.bg, "#26215C")
    c = Wrapped_cardModel(v, "time", false)
    eq(t, "time lead", c.lead, "You watched for")
    eq(t, "time headline", c.headline, "789 hours")
    eq(t, "time days", c.lines[0], "That's 33 days of watching")
    eq(t, "time bg", c.bg, "#04342C")
    c = Wrapped_cardModel(v, "count", false)
    eq(t, "count lead", c.lead, "You watched")
    eq(t, "count headline", c.headline, "2,237 episodes, plus 20 movies")
    eq(t, "count bg", c.bg, "#4A1B0C")
    c = Wrapped_cardModel(v, "showOfYear", false)
    eq(t, "show lead", c.lead, "Show of the year")
    eq(t, "show headline", c.headline, "Doctor Who")
    eq(t, "show line", c.lines[0], "70 h " + Chr(183) + " 214 episodes")
    eq(t, "show poster id", c.poster.id, "abc")
    eq(t, "show bg navy", c.bg, "#042C53")
    c = Wrapped_cardModel(v, "topShows", false)
    eq(t, "top lead", c.lead, "Your top 3 shows")
    eq(t, "top row 2", c.list[1].rank + " " + c.list[1].name + " " + c.list[1].detail, "2 Taskmaster 50 h")
    eq(t, "top bg", c.bg, "#2C2C2A")
    c = Wrapped_cardModel(v, "movies", false)
    eq(t, "movie lead", c.lead, "Movie of the year")
    eq(t, "movie headline", c.headline, "The King's Speech")
    eq(t, "movie line", c.lines[0], "Watched 11 times")
    eq(t, "genre stat", c.stats[0].label + "=" + c.stats[0].value, "Top genre=Drama")
    eq(t, "movie bg", c.bg, "#4B1528")
    c = Wrapped_cardModel(v, "habits", false)
    eq(t, "habits lead", c.lead, "Your viewing style")
    eq(t, "habits headline", c.headline, "Night owl")
    eq(t, "peak", c.lines[0], "Most of it around 10 PM")
    eq(t, "biggest day", c.stats[0].label + "=" + c.stats[0].value, "Biggest day=Mar 20 " + Chr(183) + " 9 hours")
    eq(t, "streak", c.stats[1].label + "=" + c.stats[1].value, "Longest streak=12 days")
    eq(t, "habits bg", c.bg, "#412402")
    c = Wrapped_cardModel(v, "summary", false)
    eq(t, "summary lead", c.lead, "Your 2026 on Sashimi")
    eq(t, "summary stats", statsText(c.stats), "Watched=789 hours|Episodes=2,237|Movies=20|Show of the year=Doctor Who|Longest streak=12 days")
    eq(t, "summary hint", c.hint, "Press OK to close")
    eq(t, "summary bg", c.bg, "#26215C")
    c = Wrapped_cardModel(v, "habits", true)
    eq(t, "peak 24h", c.lines[0], "Most of it around 22:00")
end sub

sub testCardShowUnmatched(t as object)
    w = fullWire() : w.showOfYear.id = invalid
    c = Wrapped_cardModel(Wrapped_fromResponse(200, w), "showOfYear", false)
    eq(t, "tile id empty", c.poster.id, "")
    eq(t, "tile name", c.poster.name, "Doctor Who")
end sub

sub testCardMovieUnmatched(t as object)
    w = fullWire() : w.showOfYear = invalid : w.topShows = [] : w.movieOfYear.id = invalid
    c = Wrapped_cardModel(Wrapped_fromResponse(200, w), "movieOfYear", false)
    eq(t, "slot-4 movie lead", c.lead, "Movie of the year")
    eq(t, "slot-4 movie navy", c.bg, "#042C53")
    eq(t, "slot-4 movie tile", c.poster.id + "|" + c.poster.name, "|The King's Speech")
    c = Wrapped_cardModel(Wrapped_fromResponse(200, w), "movies", false)
    eq(t, "genre-only lead", c.lead, "Top genre")
    eq(t, "genre-only headline", c.headline, "Drama")
    eq(t, "genre-only no poster", c.poster, invalid)
    c = Wrapped_cardModel(Wrapped_fromResponse(200, w), "summary", false)
    eq(t, "summary uses movie when no show", statsText(c.stats), "Watched=789 hours|Episodes=2,237|Movies=20|Show of the year=The King's Speech|Longest streak=12 days")
end sub

sub testCardMissingData(t as object)
    w = fullWire() : w.since = ""
    c = Wrapped_cardModel(Wrapped_fromResponse(200, w), "intro", false)
    eq(t, "intro no since line", c.lines.count(), 0)
    w = fullWire() : w.peakHour = invalid
    c = Wrapped_cardModel(Wrapped_fromResponse(200, w), "habits", false)
    eq(t, "no peak line", c.lines.count(), 0)
    w = fullWire() : w.biggestDay = invalid : w.longestStreakDays = 1
    c = Wrapped_cardModel(Wrapped_fromResponse(200, w), "habits", false)
    eq(t, "no habit stats", c.stats.count(), 0)
    w = fullWire() : w.episodes = 0 : w.movies = 0 : w.showOfYear = invalid : w.movieOfYear = invalid : w.longestStreakDays = 1
    c = Wrapped_cardModel(Wrapped_fromResponse(200, w), "summary", false)
    eq(t, "summary bare", statsText(c.stats), "Watched=789 hours")
    c = Wrapped_cardModel(Wrapped_fromResponse(200, fullWire()), "intro", false)
    eq(t, "all keys present", c.poster = invalid and c.list.count() = 0 and c.stats.count() = 0 and c.hint = "" and c.lead = "", true)
    eq(t, "palette text", Wrapped_palette("time").text, "#E1F5EE")
    eq(t, "palette secondary", Wrapped_palette("movieOfYear").secondary, "#B5D4F4")
end sub

sub testClockAdvance(t as object)
    s = Wrapped_storyStart(3)
    eq(t, "start index", s.index, 0)
    eq(t, "start count", s.count, 3)
    Wrapped_storyTick(s, 5.9) : eq(t, "not yet", s.index, 0)
    Wrapped_storyTick(s, 0.1) : eq(t, "advanced", s.index, 1) : eq(t, "reset", s.elapsed, 0.0)
    eq(t, "bar before", Wrapped_barFill(s, 0), 1.0) : eq(t, "bar after", Wrapped_barFill(s, 2), 0.0)
    Wrapped_storyTick(s, 3.0)
    eq(t, "bar current", Wrapped_barFill(s, 1), 0.5)
    Wrapped_storyPrev(s)
    eq(t, "prev goes back", s.index, 0) : eq(t, "prev resets elapsed", s.elapsed, 0.0)
end sub

sub testClockEnds(t as object)
    s = Wrapped_storyStart(3) : Wrapped_storyPrev(s)
    eq(t, "prev on first stays", s.index, 0) : eq(t, "prev on first not done", s.done, false)
    Wrapped_storyTick(s, 4.0) : Wrapped_storyPrev(s)
    eq(t, "prev on first restarts", s.elapsed, 0.0)
    Wrapped_storyNext(s) : Wrapped_storyNext(s) : eq(t, "on last", s.index, 2)
    Wrapped_storyTick(s, 7.0) : eq(t, "last does not auto-close", s.done, false) : eq(t, "last stays", s.index, 2)
    eq(t, "last bar full", Wrapped_barFill(s, 2), 1.0)
    Wrapped_storyNext(s) : eq(t, "next on last closes", s.done, true) : eq(t, "index in range", s.index, 2)
    Wrapped_storyTick(s, 1.0) : eq(t, "done ignores ticks", s.index, 2)
end sub

sub testClockPause(t as object)
    s = Wrapped_storyStart(3) : Wrapped_storyTogglePause(s) : Wrapped_storyTick(s, 10.0)
    eq(t, "paused holds", s.index, 0) : eq(t, "paused flag", s.paused, true)
    Wrapped_storyTogglePause(s) : eq(t, "toggle resumes", s.paused, false)
    Wrapped_storyTogglePause(s)
    Wrapped_storyNext(s) : eq(t, "move resumes", s.paused, false) : eq(t, "moved", s.index, 1)
    Wrapped_storyTogglePause(s) : Wrapped_storyPrev(s) : eq(t, "prev resumes", s.paused, false)
end sub

sub testStoryLayout(t as object)
    eq(t, "bar width 8", Wrapped_barWidth(8), 205)
    eq(t, "bar x 8 last", Wrapped_barX(8, 7), 1519)
    eq(t, "bar width 1", Wrapped_barWidth(1), 1728)
    eq(t, "bar width 0", Wrapped_barWidth(0), 1728)
    tops = Wrapped_stackTops([40, 200, 50], 20, 1080, 120)
    eq(t, "stack count", tops.count(), 3)
    eq(t, "stack centred", tops[0], 375)
    eq(t, "stack second", tops[1], 435)
    eq(t, "stack third", tops[2], 655)
    tall = Wrapped_stackTops([600, 600], 20, 1080, 120)
    eq(t, "stack clamps to min", tall[0], 120)
    eq(t, "stack empty", Wrapped_stackTops([], 20, 1080, 120).count(), 0)
    eq(t, "tile no id", Wrapped_showsTile("", "ready"), true)
    eq(t, "tile loading", Wrapped_showsTile("x", "loading"), true)
    eq(t, "tile failed", Wrapped_showsTile("x", "failed"), true)
    eq(t, "tile none yet", Wrapped_showsTile("x", "none"), true)
    eq(t, "tile ready", Wrapped_showsTile("x", "ready"), false)
end sub

' A 5xx or a timeout is held for 5 minutes (not re-asked on every Home
' reload) and never shown.
sub testFailedCache(t as object)
    c = Wrapped_cacheAfterFetch({ key: "s|u1", view: Wrapped_fromResponse(500, invalid) }, "s|u1", 5000)
    eq(t, "failed cached", c <> invalid, true)
    if c = invalid then return
    eq(t, "failed cached at", c.fetchedAt, 5000)
    eq(t, "failed fresh for 5 min", Wrapped_needsFetch(c, "s|u1", 5299), false)
    eq(t, "failed asks again at 5 min", Wrapped_needsFetch(c, "s|u1", 5300), true)
    eq(t, "failed never shown", Wrapped_entryFor(c, "s|u1"), invalid)
    miss = Wrapped_cacheAfterFetch({ key: "s|u1", view: Wrapped_fromResponse(404, invalid) }, "s|u1", 5000)
    eq(t, "404 still 30 min", Wrapped_needsFetch(miss, "s|u1", 5300), false)
    eq(t, "404 asks again at 30 min", Wrapped_needsFetch(miss, "s|u1", 6800), true)
    ' A refresh that fails keeps the last good answer on Home (the tile does
    ' not vanish on a blip) and is still asked again 5 minutes later.
    good = Wrapped_cacheAfterFetch({ key: "s|u1", view: Wrapped_fromResponse(200, fullWire()) }, "s|u1", 1000)
    kept = Wrapped_cacheAfterFetch({ key: "s|u1", view: Wrapped_fromResponse(500, invalid) }, "s|u1", 2800, good)
    eq(t, "blip keeps good view", Wrapped_entryFor(kept, "s|u1") <> invalid, true)
    eq(t, "blip held 5 min", Wrapped_needsFetch(kept, "s|u1", 3099), false)
    eq(t, "blip asks again at 5 min", Wrapped_needsFetch(kept, "s|u1", 3100), true)
    back = Wrapped_cacheAfterFetch({ key: "s|u1", view: Wrapped_fromResponse(200, fullWire()) }, "s|u1", 3100, kept)
    eq(t, "success clears the hold", Wrapped_needsFetch(back, "s|u1", 4899), false)
    eq(t, "success back to 30 min", Wrapped_needsFetch(back, "s|u1", 4900), true)
    other = Wrapped_cacheAfterFetch({ key: "s|u2", view: Wrapped_fromResponse(500, invalid) }, "s|u2", 2800, good)
    eq(t, "blip never keeps another user's view", Wrapped_entryFor(other, "s|u2"), invalid)
    lost = Wrapped_cacheAfterFetch({ key: "s|u1", view: Wrapped_fromResponse(404, invalid) }, "s|u1", 2800, good)
    eq(t, "404 drops the good view", Wrapped_entryFor(lost, "s|u1"), invalid)
end sub

' The story's list holds five rows, so the count and the list stop there.
sub testTopShowsCap(t as object)
    w = fullWire()
    w.topShows = []
    for i = 1 to 7
        w.topShows.push({ id: "s" + i.ToStr(), name: "Show " + i.ToStr(), seconds: 100000 - i * 1000 })
    end for
    v = Wrapped_fromResponse(200, w)
    eq(t, "top shows capped", v.topShows.count(), 5)
    eq(t, "cap keeps order", v.topShows[4].name, "Show 5")
    c = Wrapped_cardModel(v, "topShows", false)
    eq(t, "top 5 lead", c.lead, "Your top 5 shows")
    eq(t, "top 5 rows", c.list.count(), 5)
end sub

' A show of the year with a top genre but no movie: the movies card plays
' genre-only.
sub testCardGenreOnlyWithShow(t as object)
    w = fullWire() : w.movieOfYear = invalid : w.movies = 0
    v = Wrapped_fromResponse(200, w)
    eq(t, "show+genre cards", Wrapped_cards(v).join(","), "intro,time,count,showOfYear,topShows,movies,habits,summary")
    c = Wrapped_cardModel(v, "movies", false)
    eq(t, "show+genre lead", c.lead, "Top genre")
    eq(t, "show+genre headline", c.headline, "Drama")
    eq(t, "show+genre no poster", c.poster, invalid)
    eq(t, "show+genre no stats", c.stats.count(), 0)
end sub

' Plugin 0.5 lists the caller's earlier Wrapped years; older servers omit it.
sub testPastYearsKept(t as object)
    w = fullWire() : w.pastYears = [2025, 2024.0]
    v = Wrapped_fromResponse(200, w)
    eq(t, "pastYears kept", v.pastYears.count(), 2)
    eq(t, "pastYears newest first", v.pastYears[0], 2025)
    eq(t, "pastYears float -> int", v.pastYears[1], 2024)
    eq(t, "pastYears missing -> []", Wrapped_fromResponse(200, fullWire()).pastYears.count(), 0)
    eq(t, "pastYears null -> []", Wrapped_fromResponse(200, ParseJSON("{""year"":2026,""pastYears"":null}")).pastYears.count(), 0)
    eq(t, "pastYears wire", Wrapped_fromResponse(200, ParseJSON("{""year"":2026,""pastYears"":[2025,2023]}")).pastYears.count(), 2)
    eq(t, "pastYears junk skipped", Wrapped_fromResponse(200, { pastYears: ["x", 0, 2025] }).pastYears.count(), 1)
    eq(t, "404 view pastYears", Wrapped_fromResponse(404, invalid).pastYears.count(), 0)
end sub

function ints(a as object) as string
    parts = []
    for each n in a
        parts.push(n.ToStr())
    end for
    return parts.join(",")
end function

sub testRowYears(t as object)
    eq(t, "row years", ints(Wrapped_rowYears(2026, [2025, 2024])), "2026,2025,2024")
    eq(t, "row years none past", ints(Wrapped_rowYears(2026, [])), "2026")
    eq(t, "row years invalid past", ints(Wrapped_rowYears(2026, invalid)), "2026")
    eq(t, "row years no current", Wrapped_rowYears(0, [2025]).count(), 0)
    eq(t, "row years dedupe", ints(Wrapped_rowYears(2026, [2026, 2025, 2025])), "2026,2025")
end sub

sub testYearRequestPath(t as object)
    eq(t, "year path", Wrapped_yearRequestPath("", 2025), "/SashimiLists/Wrapped?year=2025")
    eq(t, "year path tz", Wrapped_yearRequestPath("America/Denver", 2025), "/SashimiLists/Wrapped?year=2025&tz=America%2FDenver")
end sub

sub testYearsAfterFetch(t as object)
    w = fullWire() : w.year = 2025
    v25 = Wrapped_fromResponse(200, w)
    want = Wrapped_yearKey("s|u1", 2025)
    s = Wrapped_yearsAfterFetch({ key: "s|u1", year: 2025, view: v25 }, "s|u1", want, invalid)
    eq(t, "year cached", Wrapped_yearEntryFor(s, "s|u1", 2025).year, 2025)
    eq(t, "year other user", Wrapped_yearEntryFor(s, "s|u2", 2025), invalid)
    eq(t, "year not fetched", Wrapped_yearEntryFor(s, "s|u1", 2024), invalid)
    eq(t, "stale user dropped", Wrapped_yearsAfterFetch({ key: "s|u2", year: 2025, view: v25 }, "s|u1", want, s), invalid)
    eq(t, "stale year dropped", Wrapped_yearsAfterFetch({ key: "s|u1", year: 2025, view: v25 }, "s|u1", Wrapped_yearKey("s|u1", 2024), s), invalid)
    eq(t, "server answered another year", Wrapped_yearsAfterFetch({ key: "s|u1", year: 2024, view: v25 }, "s|u1", Wrapped_yearKey("s|u1", 2024), s), invalid)
    eq(t, "failed year dropped", Wrapped_yearsAfterFetch({ key: "s|u1", year: 2025, view: Wrapped_fromResponse(500, invalid) }, "s|u1", want, s), invalid)
    eq(t, "404 year dropped", Wrapped_yearsAfterFetch({ key: "s|u1", year: 2025, view: Wrapped_fromResponse(404, invalid) }, "s|u1", want, s), invalid)
    w = fullWire() : w.year = 2024
    s2 = Wrapped_yearsAfterFetch({ key: "s|u1", year: 2024, view: Wrapped_fromResponse(200, w) }, "s|u1", Wrapped_yearKey("s|u1", 2024), s)
    eq(t, "second year added", Wrapped_yearEntryFor(s2, "s|u1", 2024).year, 2024)
    eq(t, "first year kept", Wrapped_yearEntryFor(s2, "s|u1", 2025).year, 2025)
    s3 = Wrapped_yearsAfterFetch({ key: "s|u2", year: 2024, view: Wrapped_fromResponse(200, w) }, "s|u2", Wrapped_yearKey("s|u2", 2024), s2)
    eq(t, "new user starts fresh", Wrapped_yearEntryFor(s3, "s|u2", 2025), invalid)
    eq(t, "year key", Wrapped_yearKey("s|u1", 2025), "s|u1#2025")
end sub
