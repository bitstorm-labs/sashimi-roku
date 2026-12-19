' Off-device tests for source/utils/TrackMemory.bs: the subtitle and audio
' picks remembered per item and per series (Apple's PlaybackTrackMemory):
' keys, the 12-hour lifetime, the 20-entry cap, which entry a recall takes,
' and how a pick finds its track in another episode's file.

sub main()
    t = { passed: 0, failed: 0 }
    now = 100000
    hour = 3600

    ' ---- keys ----
    eq(t, "jellyfin item key is the bare id", TrackMemory_key("abc", "srv1", "jellyfin"), "abc")
    eq(t, "jellyfin series key", TrackMemory_seriesKey("s1", "srv1", "jellyfin"), "series:s1")
    eq(t, "plex item key is server-scoped", TrackMemory_key("42", "srv1", "plex"), "plex:srv1:42")
    eq(t, "plex series key is server-scoped", TrackMemory_seriesKey("7", "srv1", "plex"), "plex:srv1:series:7")
    eq(t, "no series id, no series key", TrackMemory_seriesKey(invalid, "srv1", "jellyfin"), "")

    ' ---- remember / recall ----
    eng = { language: "eng", title: "English (SDH)", forced: false }
    jpn = { language: "jpn", title: "Japanese 5.1" }
    e1 = TrackMemory_entry(eng, false, jpn, now)
    store = TrackMemory_remember({}, "ep1", "series:s1", e1)
    r = TrackMemory_recall(store, "ep2", "series:s1", now + hour)
    ok(t, "next episode finds the series entry", r <> invalid)
    if r <> invalid
        eq(t, "series entry carries the subtitle", r.s.title, "English (SDH)")
        eq(t, "series entry carries the audio", r.a.title, "Japanese 5.1")
    end if
    ok(t, "a movie (no series) finds its own entry", TrackMemory_recall(store, "ep1", "", now) <> invalid)
    ok(t, "another series finds nothing", TrackMemory_recall(store, "x", "series:s2", now) = invalid)

    ' Survives JSON, as the registry round-trips it.
    parsed = ParseJSON(FormatJSON(store))
    r = TrackMemory_recall(parsed, "ep9", "series:s1", now + 60)
    ok(t, "entry survives a JSON round trip", r <> invalid and r.s.language = "eng")

    ' Lifetime: 12 hours.
    ok(t, "11h59m later still recalled", TrackMemory_recall(store, "ep2", "series:s1", now + 12 * hour - 60) <> invalid)
    ok(t, "12h later forgotten", TrackMemory_recall(store, "ep2", "series:s1", now + 12 * hour) = invalid)

    ' Newer of item and series wins.
    later = TrackMemory_entry(invalid, true, invalid, now + 100)
    store2 = TrackMemory_remember(store, "ep5", "series:s1", later)
    r = TrackMemory_recall(store2, "ep1", "series:s1", now + 200)
    ok(t, "newer series entry beats older item entry", r <> invalid and r.off = true and r.s = invalid)

    ' An entry with no pick at all is no answer.
    empty = TrackMemory_entry(invalid, false, invalid, now + 300)
    store3 = TrackMemory_remember(store, "ep6", "series:s1", empty)
    ok(t, "newest entry without picks: Settings decide", TrackMemory_recall(store3, "ep7", "series:s1", now + 400) = invalid)
    ok(t, "off alone is a pick", TrackMemory_hasPick(TrackMemory_entry(invalid, true, invalid, now)))

    ' Capacity: 20 keys, the oldest evicted.
    big = {}
    for i = 1 to 25
        big = TrackMemory_remember(big, "item" + i.ToStr(), "", TrackMemory_entry(eng, false, invalid, now + i))
    end for
    eq(t, "store keeps 20 entries", big.Count(), 20)
    ok(t, "oldest evicted", not big.DoesExist("item5"))
    ok(t, "sixth oldest kept", big.DoesExist("item6"))
    ok(t, "newest kept", big.DoesExist("item25"))
    ' Expired entries are dropped on the next write.
    aged = TrackMemory_remember(store, "m1", "", TrackMemory_entry(eng, false, invalid, now + 13 * hour))
    ok(t, "expired entries dropped on write", not aged.DoesExist("ep1") and aged.DoesExist("m1"))

    ' ---- subtitle matching (Apple's matchingSubtitleStream) ----
    subs = [stx(3, "English", "eng", false), stx(4, "English (SDH)", "eng", false), stx(5, "Spanish", "spa", false), stx(6, "English Forced", "eng", true)]
    eq(t, "same title wins in language", TrackMemory_subtitleIndex(subs, eng), 4)
    eq(t, "639-1 pick matches 639-2 track", TrackMemory_subtitleIndex(subs, { language: "en", title: "Other" }), 3)
    eq(t, "language fallback skips forced", TrackMemory_subtitleIndex([stx(6, "Forced", "eng", true), stx(3, "Eng", "eng", false)], { language: "eng", title: "x" }), 3)
    eq(t, "forced pick prefers forced", TrackMemory_subtitleIndex(subs, { language: "eng", title: "x", forced: true }), 6)
    eq(t, "only forced in language still matches", TrackMemory_subtitleIndex([stx(6, "Forced", "eng", true)], { language: "eng", title: "x" }), 6)
    eq(t, "no track in language: no match", TrackMemory_subtitleIndex(subs, { language: "fre", title: "French" }), -1)
    eq(t, "same title in another language is no match", TrackMemory_subtitleIndex(subs, { language: "fre", title: "English" }), -1)
    eq(t, "untagged pick matches its title", TrackMemory_subtitleIndex([stx(8, "Commentary", "", false)], { language: "", title: "Commentary" }), 8)
    eq(t, "no pick", TrackMemory_subtitleIndex(subs, invalid), -1)

    ' ---- audio (Apple's audioStreamIndex) ----
    auds = [aud(1, "English 5.1", "eng", true), aud(2, "Japanese 2.0", "jpn", false), aud(3, "Japanese 5.1", "jpn", true), aud(4, "Commentary", "eng", false)]
    eq(t, "exact audio title", TrackMemory_audioIndex(auds, jpn, ""), 3)
    eq(t, "language falls to default-flagged", TrackMemory_audioIndex(auds, { language: "ja", title: "Japanese" }, ""), 3)
    eq(t, "language falls to first without default", TrackMemory_audioIndex([aud(2, "a", "jpn", false), aud(5, "b", "jpn", false)], { language: "jpn", title: "x" }, ""), 2)
    ' The Settings language takes its default-flagged track too, not the
    ' first in that language.
    eq(t, "no match falls back to Settings language", TrackMemory_audioIndex(auds, { language: "fre", title: "French" }, "ja"), 3)
    eq(t, "no pick uses Settings language", TrackMemory_audioIndex(auds, invalid, "en"), 1)
    eq(t, "no pick, no setting: file default", TrackMemory_audioIndex(auds, invalid, ""), -1)

    ' A commentary that comes first in the language is passed over, unless
    ' the remembered pick was that commentary (matched by its title).
    film = [aud(1, "English - Commentary - AAC - Stereo", "eng", false), aud(2, "English - DTS - 5.1", "eng", false), aud(3, "French - AC3 - 5.1", "fre", true)]
    eq(t, "language pick skips commentary", TrackMemory_audioIndex(film, { language: "en", title: "English - EAC3 - 5.1" }, ""), 2)
    eq(t, "commentary pick by title", TrackMemory_audioIndex(film, { language: "en", title: "English - Commentary - AAC - Stereo" }, ""), 1)
    eq(t, "Settings language skips commentary", TrackMemory_audioIndex(film, invalid, "en"), 2)

    ' pickOf
    p = TrackMemory_pickOf(stx(6, "English Forced", "eng", true))
    ok(t, "pickOf keeps language, title, forced", p.language = "eng" and p.title = "English Forced" and p.forced = true)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

function stx(index as integer, title as string, language as string, forced as boolean) as object
    return { index: index, title: title, language: language, isForced: forced, isDefault: false }
end function

function aud(index as integer, title as string, language as string, isDefault as boolean) as object
    return { index: index, title: title, language: language, isDefault: isDefault }
end function

sub ok(t as object, name as string, cond as boolean)
    if cond
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name
    end if
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else if (type(actual) = "Integer" or type(actual) = "roInt") and (type(expected) = "Integer" or type(expected) = "roInt") and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected '"; expected; "' got '"; actual; "'"
    end if
end sub
