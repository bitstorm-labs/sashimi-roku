' Off-device tests for source/utils/PlexMap.bs: Plex metadata read into the
' Jellyfin BaseItemDto shape. Fixtures are small synthetic shapes of real
' Plex answers (ids, titles and paths are made up).

sub main()
    t = { passed: 0, failed: 0 }

    testMovie(t)
    testEpisode(t)
    testShow(t)
    testSeason(t)
    testResume(t)
    testStreams(t)
    testMarkers(t)
    testViews(t)
    testSparseItem(t)
    testItemsTotal(t)
    testItemsQuery(t)
    testRegularFirst(t)
    testSearchHubs(t)
    testTrailers(t)
    testNextEpisode(t)
    testTheme(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    same = false
    if type(actual) = type(expected)
        same = (actual = expected)
    else if (type(actual) = "roLongInteger" or type(actual) = "LongInteger") and (type(expected) = "roLongInteger" or type(expected) = "LongInteger")
        same = (actual = expected)
    end if
    if same
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

function movieMd() as object
    return {
        ratingKey: "101", key: "/library/metadata/101", type: "movie", title: "Movie A"
        summary: "A plot.", year: 2020, contentRating: "PG-13", audienceRating: 8.5, rating: 7.0
        studio: "Studio A", duration: 5400000, originallyAvailableAt: "2020-03-04"
        thumb: "/library/metadata/101/thumb/1700000001", art: "/library/metadata/101/art/1700000002"
        Image: [
            { type: "coverPoster", url: "/library/metadata/101/thumb/1700000001" }
            { type: "clearLogo", url: "/library/metadata/101/clearLogo/1700000003" }
        ]
        Genre: [{ tag: "Drama" }, { tag: "Crime" }]
        Guid: [{ id: "imdb://tt0000001" }, { id: "tmdb://555" }, { id: "tvdb://777" }]
        Role: [{ tag: "Actor A", role: "Hero", tagKey: "k1", thumb: "https://img.example/a.jpg" }]
        Director: [{ tag: "Director A", tagKey: "k2" }]
        Writer: [{ tag: "Writer A", tagKey: "k3", thumb: "https://img.example/w.jpg" }]
    }
end function

sub testMovie(t as object)
    mv = PlexMap_item(movieMd())
    eq(t, "movie id", mv.Id, "101")
    eq(t, "movie name", mv.Name, "Movie A")
    eq(t, "movie type", mv.Type, "Movie")
    eq(t, "movie overview", mv.Overview, "A plot.")
    eq(t, "movie year", mv.ProductionYear, 2020)
    eq(t, "movie rating", mv.OfficialRating, "PG-13")
    eq(t, "movie community", mv.CommunityRating, 8.5)
    eq(t, "movie genres", mv.Genres.Count(), 2)
    eq(t, "movie genre 0", mv.Genres[0], "Drama")
    eq(t, "movie studio", mv.Studios[0].Name, "Studio A")
    ' 5,400,000 ms is 54,000,000,000 ticks: more than 32 bits
    eq(t, "movie ticks", mv.RunTimeTicks, 54000000000&)
    eq(t, "movie premiere", mv.PremiereDate, "2020-03-04T00:00:00.0000000Z")
    eq(t, "movie tmdb", mv.ProviderIds.Tmdb, "555")
    eq(t, "movie tvdb", mv.ProviderIds.Tvdb, "777")
    eq(t, "movie imdb", mv.ProviderIds.Imdb, "tt0000001")
    eq(t, "movie primary tag", mv.ImageTags.Primary, "1700000001")
    eq(t, "movie backdrop tag", mv.BackdropImageTags[0], "1700000002")
    eq(t, "movie logo tag", mv.ImageTags.Logo, "1700000003")
    eq(t, "movie plex thumb", mv.PlexThumb, "/library/metadata/101/thumb/1700000001")
    eq(t, "movie plex logo", mv.PlexLogo, "/library/metadata/101/clearLogo/1700000003")
    eq(t, "movie plex key", mv.PlexKey, "/library/metadata/101")
    eq(t, "movie people", mv.People.Count(), 3)
    eq(t, "actor", mv.People[0].Type, "Actor")
    eq(t, "actor role", mv.People[0].Role, "Hero")
    eq(t, "actor image", mv.People[0].PrimaryImageTag, "p")
    eq(t, "director", mv.People[1].Type, "Director")
    eq(t, "director no image", mv.People[1].PrimaryImageTag, "")
    eq(t, "writer", mv.People[2].Type, "Writer")
    eq(t, "movie chapters", mv.Chapters.Count(), 0)
    eq(t, "movie unplayed", mv.UserData.UnplayedItemCount, 0)
    eq(t, "movie favorite", mv.UserData.IsFavorite, false)
end sub

sub testEpisode(t as object)
    e = PlexMap_item({
        ratingKey: "301", type: "episode", title: "Pilot", index: 2, parentIndex: 1
        parentRatingKey: "201", grandparentRatingKey: "11"
        grandparentTitle: "Show A", parentTitle: "Season 1"
        thumb: "/library/metadata/301/thumb/1700000010"
        parentThumb: "/library/metadata/201/thumb/1700000011"
        grandparentThumb: "/library/metadata/11/thumb/1700000012"
        grandparentArt: "/library/metadata/11/art/1700000013"
        Image: [{ type: "clearLogo", url: "/library/metadata/11/clearLogo/1700000014" }, { type: "snapshot", url: "/library/metadata/301/thumb/1700000010" }]
    })
    eq(t, "ep type", e.Type, "Episode")
    eq(t, "ep series id", e.SeriesId, "11")
    eq(t, "ep season id", e.SeasonId, "201")
    eq(t, "ep series name", e.SeriesName, "Show A")
    eq(t, "ep season name", e.SeasonName, "Season 1")
    eq(t, "ep index", e.IndexNumber, 2)
    eq(t, "ep parent index", e.ParentIndexNumber, 1)
    eq(t, "ep primary", e.ImageTags.Primary, "1700000010")
    eq(t, "ep thumb", e.ImageTags.Thumb, "1700000010")
    eq(t, "ep parent thumb", e.ParentThumbImageTag, "1700000011")
    eq(t, "ep parent thumb item", e.ParentThumbItemId, "201")
    eq(t, "ep series primary", e.SeriesPrimaryImageTag, "1700000012")
    eq(t, "ep parent backdrop", e.ParentBackdropImageTags[0], "1700000013")
    eq(t, "ep parent backdrop item", e.ParentBackdropItemId, "11")
    eq(t, "ep parent logo", e.ParentLogoImageTag, "1700000014")
    eq(t, "ep parent logo item", e.ParentLogoItemId, "11")
    eq(t, "ep plex gp thumb", e.PlexGrandparentThumb, "/library/metadata/11/thumb/1700000012")
    eq(t, "ep own backdrop", e.BackdropImageTags.Count(), 0)
end sub

sub testShow(t as object)
    s = PlexMap_item({ ratingKey: "11", type: "show", title: "Show A", leafCount: 20, viewedLeafCount: 15, childCount: 3, thumb: "/library/metadata/11/thumb" })
    eq(t, "show type", s.Type, "Series")
    eq(t, "show unplayed", s.UserData.UnplayedItemCount, 5)
    eq(t, "show child count", s.ChildCount, 3)
    eq(t, "show not played", s.UserData.Played, false)
    eq(t, "show tag without timestamp", s.ImageTags.Primary, "p")
    done = PlexMap_item({ ratingKey: "12", type: "show", leafCount: 4, viewedLeafCount: 4, viewCount: 1 })
    eq(t, "show all watched", done.UserData.Played, true)
    eq(t, "show all watched unplayed", done.UserData.UnplayedItemCount, 0)
end sub

sub testSeason(t as object)
    s = PlexMap_item({ ratingKey: "201", type: "season", title: "Season 1", index: 1, parentRatingKey: "11", parentTitle: "Show A", leafCount: 10, viewedLeafCount: 4, parentThumb: "/library/metadata/11/thumb/1700000020" })
    eq(t, "season type", s.Type, "Season")
    eq(t, "season series", s.SeriesId, "11")
    eq(t, "season series name", s.SeriesName, "Show A")
    eq(t, "season index", s.IndexNumber, 1)
    eq(t, "season unplayed", s.UserData.UnplayedItemCount, 6)
    eq(t, "season child count", s.ChildCount, 10)
    eq(t, "season series primary", s.SeriesPrimaryImageTag, "1700000020")
end sub

sub testResume(t as object)
    r = PlexMap_item({ ratingKey: "5", type: "movie", viewOffset: 600000 })
    eq(t, "resume ticks", r.UserData.PlaybackPositionTicks, 6000000000&)
    eq(t, "resume not played", r.UserData.Played, false)
    ' lastViewedAt (epoch seconds) -> the date string ContinueWatching parses
    d = PlexMap_item({ ratingKey: "7", type: "episode", lastViewedAt: 1655089388, viewOffset: 1000 })
    eq(t, "last played string", d.UserData.LastPlayedDate, "2022-06-13T03:03:08.0000000Z")
    eq(t, "last played parses", ContinueWatching_playedSeconds(d).ToStr(), "1655089388")
    eq(t, "no last played key", r.UserData.DoesExist("LastPlayedDate"), false)
    w = PlexMap_item({ ratingKey: "6", type: "movie", viewCount: 2 })
    eq(t, "watched", w.UserData.Played, true)
    eq(t, "play count", w.UserData.PlayCount, 2)
    eq(t, "no offset", w.UserData.PlaybackPositionTicks, 0&)
    ' The cards draw progress from PlayedPercentage (Jellyfin sends it; Plex has
    ' only viewOffset and duration). 1.9.1: Continue Watching on Plex had no bars.
    p = PlexMap_item({ ratingKey: "8", type: "movie", viewOffset: 1800000, duration: 7200000 })
    eq(t, "percent from offset", p.UserData.PlayedPercentage, 25.0)
    rw = PlexMap_item({ ratingKey: "9", type: "episode", viewOffset: 600000, duration: 2400000, viewCount: 1 })
    eq(t, "percent on a rewatch", rw.UserData.PlayedPercentage, 25.0)
    eq(t, "no percent without offset", w.UserData.DoesExist("PlayedPercentage"), false)
    eq(t, "no percent without duration", r.UserData.DoesExist("PlayedPercentage"), false)
end sub

function streamsMd() as object
    return {
        Media: [{
            id: 1, container: "mkv", bitrate: 20000, duration: 5400000, width: 3840
            Part: [{
                id: 900, key: "/library/parts/900/1/file.mkv", size: 123456789
                Stream: [
                    { id: 11, streamType: 1, codec: "hevc", width: 3840, height: 2160, colorTrc: "smpte2084", displayTitle: "4K", default: true }
                    { id: 12, streamType: 2, codec: "eac3", channels: 6, languageCode: "eng", displayTitle: "English (EAC3 5.1)", default: true }
                    { id: 13, streamType: 2, codec: "aac", channels: 2, languageCode: "spa", displayTitle: "Spanish (AAC)" }
                    { id: 14, streamType: 3, codec: "pgs", languageCode: "eng", displayTitle: "English (PGS)" }
                    { id: 15, streamType: 3, codec: "srt", languageCode: "eng", displayTitle: "English (SRT)", forced: true, key: "/library/streams/15" }
                ]
            }]
        }]
    }
end function

sub testStreams(t as object)
    src = PlexMap_mediaSources(streamsMd())
    eq(t, "source count", src.Count(), 1)
    s = src[0]
    eq(t, "source id", s.Id, "900")
    eq(t, "source container", s.Container, "mkv")
    eq(t, "source bitrate", s.Bitrate, 20000000)
    eq(t, "source size", s.Size, 123456789)
    eq(t, "source ticks", s.RunTimeTicks, 54000000000&)
    eq(t, "source part key", s.PlexPartKey, "/library/parts/900/1/file.mkv")
    eq(t, "stream count", s.MediaStreams.Count(), 5)
    v = s.MediaStreams[0]
    eq(t, "video type", v.Type, "Video")
    eq(t, "video index", v.Index, 11)
    eq(t, "video codec", v.Codec, "hevc")
    eq(t, "video hdr10", v.VideoRange, "HDR")
    eq(t, "video width", v.Width, 3840)
    eq(t, "video default", v.IsDefault, true)
    eq(t, "audio type", s.MediaStreams[1].Type, "Audio")
    eq(t, "audio channels", s.MediaStreams[1].Channels, 6)
    eq(t, "audio lang", s.MediaStreams[2].Language, "spa")
    eq(t, "audio not default", s.MediaStreams[2].IsDefault, false)
    eq(t, "pgs type", s.MediaStreams[3].Type, "Subtitle")
    eq(t, "pgs index is stream id", s.MediaStreams[3].Index, 14)
    eq(t, "pgs embedded", s.MediaStreams[3].IsExternal, false)
    eq(t, "srt forced", s.MediaStreams[4].IsForced, true)
    eq(t, "srt external", s.MediaStreams[4].IsExternal, true)

    hlg = PlexMap_mediaSources({ Media: [{ Part: [{ id: 1, Stream: [{ id: 1, streamType: 1, colorTrc: "arib-std-b67" }] }] }] })
    eq(t, "hlg", hlg[0].MediaStreams[0].VideoRange, "HDR")
    dv = PlexMap_mediaSources({ Media: [{ Part: [{ id: 1, Stream: [{ id: 1, streamType: 1, colorTrc: "smpte2084", DOVIPresent: true, DOVIProfile: 8 }] }] }] })
    eq(t, "dovi", dv[0].MediaStreams[0].VideoRange, "DOVI")
    sdr = PlexMap_mediaSources({ Media: [{ Part: [{ id: 1, Stream: [{ id: 1, streamType: 1, colorTrc: "bt709" }] }] }] })
    eq(t, "sdr", sdr[0].MediaStreams[0].VideoRange, "SDR")
end sub

sub testMarkers(t as object)
    seg = PlexMap_segments({ Marker: [
        { type: "intro", startTimeOffset: 0, endTimeOffset: 90000 }
        { type: "credits", startTimeOffset: 2441616, endTimeOffset: 2466240 }
        { type: "commercial", startTimeOffset: 1, endTimeOffset: 2 }
    ] })
    eq(t, "segment count", seg.Count(), 2)
    eq(t, "intro type", seg[0].segType, "Introduction")
    eq(t, "intro start", seg[0].startSec, 0.0)
    eq(t, "intro end", seg[0].endSec, 90.0)
    eq(t, "credits type", seg[1].segType, "Credits")
    eq(t, "credits start", seg[1].startSec, 2441.616)
    eq(t, "no markers", PlexMap_segments({}).Count(), 0)
end sub

sub testViews(t as object)
    v = PlexMap_views({ Directory: [
        { key: "1", title: "Movies", type: "movie" }
        { key: "2", title: "TV", type: "show" }
        { key: "3", title: "Music", type: "artist" }
    ] })
    eq(t, "views count", v.Items.Count(), 2)
    eq(t, "view id", v.Items[0].Id, "1")
    eq(t, "view name", v.Items[0].Name, "Movies")
    eq(t, "view type", v.Items[0].Type, "CollectionFolder")
    eq(t, "movie collection", v.Items[0].CollectionType, "movies")
    eq(t, "show collection", v.Items[1].CollectionType, "tvshows")
end sub

sub testSparseItem(t as object)
    mv = PlexMap_item({ ratingKey: "9", type: "movie", title: "Sparse" })
    eq(t, "sparse image tags", mv.ImageTags.Count(), 0)
    eq(t, "sparse backdrops", mv.BackdropImageTags.Count(), 0)
    eq(t, "sparse media", mv.MediaSources.Count(), 0)
    eq(t, "sparse providers", mv.ProviderIds.Count(), 0)
    eq(t, "sparse people", mv.People.Count(), 0)
    eq(t, "sparse genres", mv.Genres.Count(), 0)
    eq(t, "sparse no year", type(mv.ProductionYear), "Invalid")
    eq(t, "sparse parent thumb", mv.PlexParentThumb, "")
    ep = PlexMap_item({ ratingKey: "8", type: "episode" })
    eq(t, "sparse episode series tag", ep.SeriesPrimaryImageTag, "")
    eq(t, "sparse episode parent backdrop", ep.ParentBackdropImageTags.Count(), 0)
    eq(t, "sparse invalid", PlexMap_item(invalid).Id, "")
    eq(t, "sparse segments", PlexMap_segments(invalid).Count(), 0)
    eq(t, "sparse providers invalid", PlexMap_providerIds(invalid).Count(), 0)
end sub

sub testItemsTotal(t as object)
    a = PlexMap_items({ size: 2, totalSize: 50, Metadata: [{ ratingKey: "1", type: "movie" }, { ratingKey: "2", type: "movie" }] })
    eq(t, "items count", a.Items.Count(), 2)
    eq(t, "total from totalSize", a.TotalRecordCount, 50)
    b = PlexMap_items({ size: 1, Metadata: [{ ratingKey: "1", type: "movie" }] })
    eq(t, "total from size", b.TotalRecordCount, 1)
    c = PlexMap_items({ Metadata: [{ ratingKey: "1" }, { ratingKey: "2" }, { ratingKey: "3" }] })
    eq(t, "total from count", c.TotalRecordCount, 3)
    eq(t, "empty", PlexMap_items({}).TotalRecordCount, 0)
end sub

sub testItemsQuery(t as object)
    ' library grid: movie section, title sort, paging
    a = PlexMap_itemsQuery({ parentId: "3", includeItemTypes: "Movie", sortBy: "SortName", sortOrder: "Ascending", limit: 50, startIndex: 100 })
    eq(t, "q path", a.path, "/library/sections/3/all")
    eq(t, "q movie type", a.query.type, "1")
    eq(t, "q sort", a.query.sort, "titleSort")
    eq(t, "q start", a.query["X-Plex-Container-Start"], "100")
    eq(t, "q size", a.query["X-Plex-Container-Size"], "50")

    ' show section, descending, other sort keys
    b = PlexMap_itemsQuery({ parentId: "4", includeTypes: "Series", sortBy: "DateCreated", sortOrder: "Descending" })
    eq(t, "q show type", b.query.type, "2")
    eq(t, "q added desc", b.query.sort, "addedAt:desc")
    eq(t, "q default start", b.query["X-Plex-Container-Start"], "0")
    eq(t, "q default size", b.query["X-Plex-Container-Size"], "50")
    ' Shuffle on a TV library asks for a random episode of the LIBRARY. Its
    ' parentId is a section key ("4"), not an item: /library/metadata/4/allLeaves
    ' played episodes of whichever show happened to be item 4 (2026-12-18 review).
    sh = PlexMap_itemsQuery({ parentId: "4", parentIsLibrary: true, includeItemTypes: "Episode", sortBy: "Random", limit: 1 })
    eq(t, "shuffle path", sh.path, "/library/sections/4/all")
    eq(t, "shuffle type", sh.query.type, "4")
    eq(t, "shuffle sort", sh.query.sort, "random")
    eq(t, "shuffle size", sh.query["X-Plex-Container-Size"], "1")
    eq(t, "show episodes unchanged", PlexMap_itemsQuery({ parentId: "77", includeItemTypes: "Episode" }).path, "/library/metadata/77/allLeaves")
    eq(t, "q premiere", PlexMap_itemsQuery({ parentId: "4", sortBy: "PremiereDate" }).query.sort, "originallyAvailableAt")
    eq(t, "q rating", PlexMap_itemsQuery({ parentId: "4", sortBy: "CommunityRating", sortOrder: "Descending" }).query.sort, "audienceRating:desc")
    eq(t, "q runtime", PlexMap_itemsQuery({ parentId: "4", sortBy: "Runtime" }).query.sort, "duration")
    eq(t, "q first of list", PlexMap_itemsQuery({ parentId: "4", sortBy: "SortName,ProductionYear" }).query.sort, "titleSort")
    eq(t, "q no type", type(PlexMap_itemsQuery({ parentId: "4" }).query.type), "Invalid")

    ' filters
    eq(t, "q played", PlexMap_itemsQuery({ parentId: "3", isPlayed: true }).query.unwatched, "0")
    eq(t, "q unplayed", PlexMap_itemsQuery({ parentId: "3", isPlayed: false }).query.unwatched, "1")
    eq(t, "q no played", type(PlexMap_itemsQuery({ parentId: "3" }).query.unwatched), "Invalid")
    eq(t, "q letter", PlexMap_itemsQuery({ parentId: "3", nameStartsWith: "B" }).query.firstCharacter, "B")
    eq(t, "q hash bucket", PlexMap_itemsQuery({ parentId: "3", nameLessThan: "A" }).query.firstCharacter, "#")

    ' episodes of a show (series Play) or a season: allLeaves, never /children
    c = PlexMap_itemsQuery({ parentId: "77", includeItemTypes: "Episode", sortBy: "ParentIndexNumber,IndexNumber", limit: 1, isPlayed: false })
    eq(t, "q leaves path", c.path, "/library/metadata/77/allLeaves")
    eq(t, "q leaves unwatched", c.query.unwatched, "1")
    eq(t, "q leaves size", c.query["X-Plex-Container-Size"], "1")
    eq(t, "q leaves no type", type(c.query.type), "Invalid")
    eq(t, "q leaves ordered by default", type(c.query.sort), "Invalid")
    eq(t, "q leaves random", PlexMap_itemsQuery({ parentId: "77", includeItemTypes: "Episode", sortBy: "Random", limit: 1 }).query.sort, "random")
    ' a show's seasons
    d = PlexMap_itemsQuery({ parentId: "77", includeItemTypes: "Season" })
    eq(t, "q seasons path", d.path, "/library/metadata/77/children")
    eq(t, "q random in section", PlexMap_itemsQuery({ parentId: "3", includeItemTypes: "Movie", sortBy: "Random" }).query.sort, "random")

    ' nothing to browse
    eq(t, "q no parent", PlexMap_itemsQuery({}).path, "")
end sub

sub testRegularFirst(t as object)
    eps = [
        { Id: "s1", ParentIndexNumber: 0, IndexNumber: 1 }
        { Id: "s2", ParentIndexNumber: 0, IndexNumber: 2 }
        { Id: "a1", ParentIndexNumber: 1, IndexNumber: 1 }
        { Id: "a2", ParentIndexNumber: 1, IndexNumber: 2 }
        { Id: "b1", ParentIndexNumber: 2, IndexNumber: 1 }
    ]
    first = PlexMap_regularFirst(eps, 0, 1)
    eq(t, "first is regular", first[0].Id, "a1")
    eq(t, "page size", first.Count(), 1)
    all = PlexMap_regularFirst(eps, 0, 10)
    eq(t, "specials last", all[3].Id + all[4].Id, "s1s2")
    eq(t, "order kept", all[0].Id + all[1].Id + all[2].Id, "a1a2b1")
    eq(t, "paged", PlexMap_regularFirst(eps, 2, 2)[0].Id, "b1")
    eq(t, "specials once regular spent", PlexMap_regularFirst(eps, 3, 1)[0].Id, "s1")
    eq(t, "past the end", PlexMap_regularFirst(eps, 9, 1).Count(), 0)
    eq(t, "only specials", PlexMap_regularFirst([eps[0]], 0, 1)[0].Id, "s1")
    eq(t, "no index = regular", PlexMap_regularFirst([{ Id: "x" }, eps[0]], 0, 1)[0].Id, "x")
    eq(t, "invalid", PlexMap_regularFirst(invalid, 0, 1).Count(), 0)
end sub

sub testSearchHubs(t as object)
    hubs = { Hub: [
        { type: "show", Metadata: [{ ratingKey: "1", type: "show", title: "S" }] }
        { type: "movie", Metadata: [{ ratingKey: "2", type: "movie", title: "M1" }, { ratingKey: "3", type: "movie", title: "M2" }] }
        { type: "episode", Metadata: [{ ratingKey: "4", type: "episode", title: "E" }] }
        { type: "actor", Directory: [{ tag: "Someone" }] }
        { type: "artist", size: 0 }
        { type: "collection", Metadata: [{ ratingKey: "9", type: "collection" }] }
    ] }
    r = PlexMap_searchResults(hubs)
    eq(t, "merged count", r.Items.Count(), 4)
    eq(t, "total", r.TotalRecordCount, 4)
    eq(t, "hub order", r.Items[0].Type + r.Items[1].Type + r.Items[3].Type, "SeriesMovieEpisode")
    eq(t, "ids", r.Items[2].Id, "3")
    eq(t, "other hubs dropped", PlexMap_searchResults({ Hub: [{ type: "actor" }] }).Items.Count(), 0)
    eq(t, "invalid", PlexMap_searchResults(invalid).Items.Count(), 0)
end sub

sub testTrailers(t as object)
    ex = { size: 3, Metadata: [
        { ratingKey: "10", type: "clip", subtype: "trailer", title: "Trailer", duration: 60000, Media: [{ container: "mp4", Part: [{ id: 5, key: "/library/parts/5/file.mp4" }] }] }
        { ratingKey: "11", type: "clip", subtype: "featurette", title: "Behind" }
        { ratingKey: "12", type: "clip", subtype: "trailer", title: "Trailer 2" }
    ] }
    r = PlexMap_trailers(ex)
    eq(t, "trailers only", r.Items.Count(), 2)
    eq(t, "first id", r.Items[0].Id, "10")
    eq(t, "playable shape", r.Items[0].MediaSources[0].PlexPartKey, "/library/parts/5/file.mp4")
    eq(t, "none", PlexMap_trailers({ Metadata: [{ ratingKey: "1", subtype: "featurette" }] }).Items.Count(), 0)
    eq(t, "invalid", PlexMap_trailers(invalid).Items.Count(), 0)
end sub

sub testNextEpisode(t as object)
    sp = { Id: "sp", ParentIndexNumber: 0 }
    a1 = { Id: "a1", ParentIndexNumber: 1 }
    a2 = { Id: "a2", ParentIndexNumber: 1 }
    eq(t, "on deck wins", PlexMap_nextEpisode(a2, [a1], [a1, a2]).Id, "a2")
    eq(t, "special on deck yields to unwatched", PlexMap_nextEpisode(sp, [sp, a1], [sp, a1]).Id, "a1")
    eq(t, "special on deck when all regular watched", PlexMap_nextEpisode(sp, [sp], [sp, a1]).Id, "sp")
    eq(t, "start over", PlexMap_nextEpisode(invalid, [], [sp, a1, a2]).Id, "a1")
    eq(t, "specials only", PlexMap_nextEpisode(invalid, [], [sp]).Id, "sp")
    eq(t, "nothing", PlexMap_nextEpisode(invalid, [], []), invalid)
end sub

sub testTheme(t as object)
    s = PlexMap_item({ ratingKey: "5", type: "show", theme: "/library/metadata/5/theme/1700000000" })
    eq(t, "theme path", s.PlexTheme, "/library/metadata/5/theme/1700000000")
    eq(t, "no theme", PlexMap_item({ ratingKey: "6", type: "show" }).PlexTheme, "")
end sub
