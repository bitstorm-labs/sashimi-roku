' Off-device tests for source/utils/HomeLoad.bs (how Home loads and
' refreshes) and the quality badge the task stamps on list items
' (source/utils/Quality.bs slim).

sub main()
    t = { passed: 0, failed: 0 }
    testDue(t)
    testFirstRender(t)
    testRefreshKinds(t)
    testStalled(t)
    testKeepLastGood(t)
    testSeriesLookups(t)
    testCwSignature(t)
    testHeroSignature(t)
    testInsertAt(t)
    testFocusAfter(t)
    testSlim(t)
    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": got "; actual; " expected "; expected
    end if
end sub

function joined(a as dynamic) as string
    if a = invalid then return "invalid"
    parts = []
    for each v in a
        parts.push(v.ToStr())
    end for
    return parts.Join(",")
end function

sub testDue(t as object)
    eq(t, "never done is due", HomeLoad_due(0, 1000, 300), true)
    eq(t, "just done is not due", HomeLoad_due(900, 1000, 300), false)
    eq(t, "due at the interval", HomeLoad_due(700, 1000, 300), true)
end sub

sub testFirstRender(t as object)
    ' Continue Watching still out: nothing goes up, whatever else is ready.
    eq(t, "waits for cw", HomeLoad_firstRenderReady({ cw: true, folders: false, hero: false, rows: false }, 3), false)
    ' The YouTube folders decide how a Continue Watching card is drawn.
    eq(t, "waits for folders", HomeLoad_firstRenderReady({ cw: false, folders: true, hero: true, rows: true }, 1), false)
    ' Continue Watching in: up at once, before the hero and the library rows.
    eq(t, "cw first", HomeLoad_firstRenderReady({ cw: false, folders: false, hero: true, rows: true }, 1), true)
    ' No Continue Watching row: wait for the first row that is coming...
    eq(t, "empty cw waits for a row", HomeLoad_firstRenderReady({ cw: false, folders: false, hero: false, rows: true }, 0), false)
    ' ...or, with nothing coming, draw the empty state.
    eq(t, "nothing at all", HomeLoad_firstRenderReady({ cw: false, folders: false, hero: false, rows: false }, 0), true)
end sub

sub testRefreshKinds(t as object)
    eq(t, "busy", HomeLoad_autoRefreshKind(true, true, false), "none")
    ' The 30 s timer never rebuilds the rows: it refreshes Continue Watching.
    eq(t, "timer is light", HomeLoad_autoRefreshKind(false, false, false), "light")
    eq(t, "stale rows parked", HomeLoad_autoRefreshKind(false, true, false), "full")
    eq(t, "stale rows browsing", HomeLoad_autoRefreshKind(false, true, true), "light")
    eq(t, "return dirty", HomeLoad_returnRefreshKind(true, 5), "full")
    eq(t, "return stale", HomeLoad_returnRefreshKind(false, 25), "light")
    eq(t, "return fresh", HomeLoad_returnRefreshKind(false, 5), "none")
end sub

sub testStalled(t as object)
    eq(t, "idle never stalls", HomeLoad_stalled(false, 0, 100000), false)
    ' One handler can wait 30 s per request: a load still hearing back
    ' within that is alive.
    eq(t, "slow load alive", HomeLoad_stalled(true, 1000, 1060), false)
    ' No answer for longer than any handler takes: the busy flag is cleared
    ' so the refreshes run again.
    eq(t, "silent load stalled", HomeLoad_stalled(true, 1000, 1090), true)
    eq(t, "long dead load", HomeLoad_stalled(true, 1000, 5000), true)
end sub

sub testKeepLastGood(t as object)
    ' A server that answered with nothing empties the row.
    eq(t, "empty answer", joined(HomeLoad_keepLastGood(true, [], ["a"])), "")
    eq(t, "fresh answer", joined(HomeLoad_keepLastGood(true, ["b"], ["a"])), "b")
    ' A failed request keeps what was there, or keeps the row hidden.
    eq(t, "failed keeps last", joined(HomeLoad_keepLastGood(false, invalid, ["a"])), "a")
    eq(t, "failed with none", joined(HomeLoad_keepLastGood(false, invalid, invalid)), "invalid")
end sub

sub testSeriesLookups(t as object)
    items = [
        { Id: "m1", Type: "Movie" }
        { Id: "s1", Type: "Series", UserData: { UnplayedItemCount: 3 } }
        { Id: "e1", Type: "Episode", SeriesId: "s1" }
        { Id: "e2", Type: "Episode", SeriesId: "s2" }
        { Id: "e3", Type: "Episode", SeriesId: "s2" }
        { Id: "e4", Type: "Episode", SeriesId: "s3" }
        { Id: "e5", Type: "Episode", SeriesId: "" }
    ]
    eq(t, "only episodes' series", joined(HomeLoad_seriesLookupIds(items)), "s2,s3")
    ' A YouTube row lists channels (Series): no lookup at all.
    eq(t, "channels need none", HomeLoad_seriesLookupIds([{ Id: "c1", Type: "Series" }, { Id: "c2", Type: "Series" }]).count(), 0)
    eq(t, "movies need none", HomeLoad_seriesLookupIds([{ Id: "m1", Type: "Movie" }]).count(), 0)
    eq(t, "no items", HomeLoad_seriesLookupIds(invalid).count(), 0)
end sub

sub testCwSignature(t as object)
    a = [{ Id: "e1", UserData: { PlaybackPositionTicks: 100, Played: false } }, { Id: "m1", UserData: {} }]
    b = [{ Id: "e1", UserData: { PlaybackPositionTicks: 100, Played: false } }, { Id: "m1", UserData: {} }]
    eq(t, "same row", HomeLoad_cwSignature(a) = HomeLoad_cwSignature(b), true)
    b[0].UserData.PlaybackPositionTicks = 200
    eq(t, "moved on", HomeLoad_cwSignature(a) = HomeLoad_cwSignature(b), false)
    eq(t, "reordered", HomeLoad_cwSignature(a) = HomeLoad_cwSignature([a[1], a[0]]), false)
    eq(t, "empty", HomeLoad_cwSignature([]), "")
end sub

sub testHeroSignature(t as object)
    eq(t, "order free", HomeLoad_heroSignature(["b", "a", "c"]), HomeLoad_heroSignature(["c", "b", "a"]))
    eq(t, "new title", HomeLoad_heroSignature(["a", "b"]) = HomeLoad_heroSignature(["a", "c"]), false)
end sub

sub testInsertAt(t as object)
    config = [
        { id: "hero", kind: "hero" }
        { id: "cw", kind: "cw" }
        { id: "fintv", kind: "fintv" }
        { id: "library_a", kind: "library" }
        { id: "library_b", kind: "library" }
    ]
    eq(t, "after cw", HomeLoad_insertAt(config, "library_a", ["cw"]), 1)
    eq(t, "between", HomeLoad_insertAt(config, "fintv", ["cw", "library_a"]), 1)
    eq(t, "first without cw", HomeLoad_insertAt(config, "cw", ["library_a"]), 0)
    ' Wrapped is pinned first: nothing goes above it.
    eq(t, "below wrapped", HomeLoad_insertAt(config, "cw", ["wrapped", "library_a"]), 1)
    eq(t, "after cw under wrapped", HomeLoad_insertAt(config, "library_b", ["wrapped", "cw", "library_a"]), 3)
end sub

sub testFocusAfter(t as object)
    ' A row going in above the viewer pushes their row down with it.
    eq(t, "insert above", joined(HomeLoad_focusAfter([2, 4], 1, false, 5)), "3,4")
    eq(t, "insert at", joined(HomeLoad_focusAfter([2, 4], 2, false, 5)), "3,4")
    eq(t, "insert below", joined(HomeLoad_focusAfter([2, 4], 3, false, 5)), "2,4")
    eq(t, "remove above", joined(HomeLoad_focusAfter([2, 4], 0, true, 4)), "1,4")
    ' The focused row itself went: the row now in its place, first card.
    eq(t, "remove focused", joined(HomeLoad_focusAfter([2, 4], 2, true, 4)), "2,0")
    eq(t, "remove focused last", joined(HomeLoad_focusAfter([3, 1], 3, true, 3)), "2,0")
    eq(t, "remove only", joined(HomeLoad_focusAfter([0, 1], 0, true, 0)), "invalid")
    eq(t, "no focus", joined(HomeLoad_focusAfter(invalid, 0, false, 3)), "invalid")
end sub

sub testSlim(t as object)
    uhd = { Id: "a", MediaStreams: [{ Type: "Audio" }, { Type: "Video", Width: 3840, Height: 2160 }] }
    hd = { Id: "b", MediaStreams: [{ Type: "Video", Width: 1920, Height: 1080 }] }
    series = { Id: "c", Type: "Series" }
    items = Quality_slim([uhd, hd, series])
    eq(t, "streams dropped", items[0].DoesExist("MediaStreams"), false)
    eq(t, "4K kept", Quality_badge(items[0]), "4K")
    eq(t, "HD kept", Quality_badge(items[1]), "HD")
    eq(t, "no streams, no badge", Quality_badge(items[2]), "")
    ' A detail item still reads its streams.
    eq(t, "unslimmed", Quality_badge({ MediaSources: [{ MediaStreams: [{ Type: "Video", Width: 640, Height: 480 }] }] }), "SD")
    eq(t, "not a list", Quality_slim(invalid), invalid)
end sub
