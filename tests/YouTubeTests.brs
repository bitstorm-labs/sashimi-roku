' Off-device tests for source/utils/YouTube.bs (is this a YouTube-style item,
' channel title cleanup, dates) and the resolution badge in Quality.bs.

sub main()
    t = { passed: 0, failed: 0 }

    testLibraryName(t)
    testIsItem(t)
    testDatedNumbers(t)
    testTitles(t)
    testBadge(t)
    testSlim(t)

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

sub testLibraryName(t as object)
    eq(t, "YouTube", YT_isLibraryName("YouTube"), true)
    eq(t, "any case, anywhere", YT_isLibraryName("My youtube stuff"), true)
    eq(t, "TV Shows", YT_isLibraryName("TV Shows"), false)
    eq(t, "invalid", YT_isLibraryName(invalid), false)
end sub

sub testIsItem(t as object)
    eq(t, "forced by the library", YT_isItem({ Type: "Episode" }, true), true)
    eq(t, "invalid", YT_isItem(invalid), false)
    eq(t, "the flag on the item", YT_isItem({ _forceYouTube: true, Type: "Episode" }), true)
    eq(t, "a plain episode is not", YT_isItem({ Type: "Episode", SeriesName: "The Office", Path: "/media/shows/The Office/s01e01.mkv" }), false)
    eq(t, "a youtube library folder", YT_isItem({ Type: "Episode", Path: "/media/youtube/Some Channel/a.mkv" }), true)
    eq(t, "any case of the folder", YT_isItem({ Type: "Episode", Path: "/media/YouTube/Some Channel/a.mkv" }), true)
    eq(t, "a windows path", YT_isItem({ Type: "Episode", Path: "D:\media\YouTube\Chan\a.mkv" }), true)
    eq(t, "a youtube-prefixed folder", YT_isItem({ Type: "Episode", Path: "/media/youtube-pf/Chan/a.mkv" }), true)
    ' A path that merely contains the word is a show, not the library.
    eq(t, "Youtube Rewind is a series", YT_isItem({ Type: "Episode", SeriesName: "Rewind", Path: "/media/shows/Youtube Rewind (2018)/Season 1/e1.mkv" }), false)
    eq(t, "a file named like it", YT_isItem({ Type: "Episode", Path: "/media/shows/X/How youtube works.mkv" }), false)
    eq(t, "library roots win", YT_isItem({ Type: "Episode", Path: "/data/pf/Chan/a.mkv" }, false, ["/data/pf"]), true)
    eq(t, "another root does not match", YT_isItem({ Type: "Episode", Path: "/data/tv/Chan/a.mkv" }, false, ["/data/pf"]), false)
    eq(t, "an empty root never matches", YT_isItem({ Type: "Episode", Path: "/data/tv/a.mkv" }, false, [""]), false)
    eq(t, "series named youtube", YT_isItem({ Type: "Episode", SeriesName: "My YouTube Picks" }), true)
    eq(t, "Pinchflat suffix on the series name", YT_isItem({ Type: "Episode", SeriesName: "Chan - Videos" }), true)
    eq(t, "Pinchflat suffix on a series", YT_isItem({ Type: "Series", Name: "Chan - Videos" }), true)
    eq(t, "the suffix on an episode's own name is not it", YT_isItem({ Type: "Episode", Name: "Chan - Videos" }), false)
    eq(t, "a bare Video", YT_isItem({ Type: "Video" }), true)
end sub

sub testDatedNumbers(t as object)
    eq(t, "S2025:E102999", YT_hasDatedEpisodeNumbers({ ParentIndexNumber: 2025, IndexNumber: 102999 }), true)
    eq(t, "a real S1:E1", YT_hasDatedEpisodeNumbers({ ParentIndexNumber: 1, IndexNumber: 1 }), false)
    eq(t, "a year season with a small episode", YT_hasDatedEpisodeNumbers({ ParentIndexNumber: 2025, IndexNumber: 12 }), false)
    eq(t, "no numbers", YT_hasDatedEpisodeNumbers({}), false)
    eq(t, "invalid", YT_hasDatedEpisodeNumbers(invalid), false)
    eq(t, "a dated item is YouTube-style", YT_isItem({ Type: "Episode", ParentIndexNumber: 2025, IndexNumber: 102999 }), true)
end sub

sub testTitles(t as object)
    eq(t, "suffix stripped", YT_cleanTitle("Some Channel - Videos"), "Some Channel")
    eq(t, "no suffix", YT_cleanTitle("Some Channel"), "Some Channel")
    eq(t, "invalid", YT_cleanTitle(invalid), "")
    eq(t, "no premiere date", YT_formatDate(invalid), "")
    eq(t, "a short string", YT_formatDate("2024"), "")
    eq(t, "no premiere date (long)", YT_formatDateLong(invalid), "")
end sub

sub testBadge(t as object)
    eq(t, "4K by width", Quality_badge({ MediaStreams: [{ Type: "Video", Width: 3840, Height: 1600 }] }), "4K")
    eq(t, "4K by height", Quality_badge({ MediaStreams: [{ Type: "Video", Width: 3000, Height: 2160 }] }), "4K")
    eq(t, "HD by width", Quality_badge({ MediaStreams: [{ Type: "Video", Width: 1280, Height: 536 }] }), "HD")
    eq(t, "HD by height", Quality_badge({ MediaStreams: [{ Type: "Video", Width: 1000, Height: 720 }] }), "HD")
    eq(t, "SD", Quality_badge({ MediaStreams: [{ Type: "Video", Width: 720, Height: 480 }] }), "SD")
    eq(t, "the video stream among others", Quality_badge({ MediaStreams: [{ Type: "Audio" }, { Type: "Video", Width: 1920, Height: 1080 }] }), "HD")
    eq(t, "the detail path's MediaSources", Quality_badge({ MediaSources: [{ MediaStreams: [{ Type: "Video", Width: 3840, Height: 2160 }] }] }), "4K")
    eq(t, "unknown dimensions", Quality_badge({ MediaStreams: [{ Type: "Video" }] }), "")
    eq(t, "no video stream", Quality_badge({ MediaStreams: [{ Type: "Audio" }] }), "")
    eq(t, "no streams (a series)", Quality_badge({ Type: "Series" }), "")
    eq(t, "invalid", Quality_badge(invalid), "")
    eq(t, "a stamped badge wins", Quality_badge({ _quality: "HD", MediaStreams: [{ Type: "Video", Width: 720, Height: 480 }] }), "HD")
end sub

sub testSlim(t as object)
    items = [{ Id: "a", MediaStreams: [{ Type: "Video", Width: 3840, Height: 2160 }, { Type: "Audio" }] }, { Id: "b" }]
    out = Quality_slim(items)
    eq(t, "returns the same array", out.count(), 2)
    eq(t, "the badge is stamped", items[0]._quality, "4K")
    eq(t, "the streams are dropped", items[0].DoesExist("MediaStreams"), false)
    eq(t, "an item without streams is untouched", items[1].DoesExist("_quality"), false)
    eq(t, "the stamped badge still reads", Quality_badge(items[0]), "4K")
    eq(t, "not a list passes through", Quality_slim(invalid) = invalid, true)
end sub
