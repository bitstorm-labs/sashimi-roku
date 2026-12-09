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
    testPinFirst(t)
    testFormat(t)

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
    eq(t, "failed refetches", Wrapped_needsFetch({ key: "s|u1", fetchedAt: 1000, view: Wrapped_fromResponse(500, invalid) }, "s|u1", 1001), true)
    eq(t, "cache key", Wrapped_cacheKey("s", "u1"), "s|u1")
end sub

sub testEntryForOtherKey(t as object)
    c = { key: "s|u1", fetchedAt: 1000, view: Wrapped_fromResponse(200, fullWire()) }
    eq(t, "own key", Wrapped_entryFor(c, "s|u1") <> invalid, true)
    eq(t, "other user never sees it", Wrapped_entryFor(c, "s|u2"), invalid)
    eq(t, "other server never sees it", Wrapped_entryFor(c, "t|u1"), invalid)
end sub

sub testPinFirst(t as object)
    eq(t, "pinned", Wrapped_pinFirst(["cw", "lib1", "wrapped", "requests"]).join(","), "wrapped,cw,lib1,requests")
    eq(t, "absent unchanged", Wrapped_pinFirst(["cw", "lib1"]).join(","), "cw,lib1")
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
