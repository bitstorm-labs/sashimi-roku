' Off-device tests for PlexMap.item feeding ImageUrl: a translated Plex
' show, season, episode and movie, read through the same tag helpers and
' builders the screens use, ask Plex's photo transcoder for the right file.
' ImageUrlTests covers the helpers on hand-built items; this pins that what
' PlexMap actually sets is what those helpers read. Fixtures are synthetic.

sub main()
    t = { passed: 0, failed: 0 }

    testShowImages(t)
    testSeasonImages(t)
    testEpisodeImages(t)
    testMovieImages(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected '"; expected; "' got '"; actual; "'"
    end if
end sub

function srv() as string
    return "https://0123abcd.plex.direct:32400"
end function

' The transcoder url for one library path, spelled out by hand (paths here
' are letters, digits and slashes, so only "/" needs encoding).
function photo(path as string, w as integer) as string
    return srv() + "/photo/:/transcode?width=" + w.ToStr() + "&height=" + (w * 4).ToStr() + "&url=" + path.Replace("/", "%2F") + "&X-Plex-Token=TOKEN"
end function

' A screen's builder call: the image of imageType for item id, its tag read
' off the item with tagFor.
function img(item as object, id as string, imageType as string, w as integer) as string
    return ImageUrl_plexImageAt(srv(), "TOKEN", id, imageType, w, ImageUrl_tagFor(item, id, imageType))
end function

function showMd() as object
    return {
        ratingKey: "100", key: "/library/metadata/100/children", type: "show", title: "Show A"
        thumb: "/library/metadata/100/thumb/14", art: "/library/metadata/100/art/12"
        Image: [{ type: "clearLogo", url: "/library/metadata/100/clearLogo/15" }]
        leafCount: 10, viewedLeafCount: 0, childCount: 1
    }
end function

function seasonMd() as object
    return {
        ratingKey: "99", key: "/library/metadata/99/children", type: "season", title: "Season 1", index: 1
        parentRatingKey: "100", parentTitle: "Show A"
        thumb: "/library/metadata/99/thumb/13", art: "/library/metadata/100/art/12"
        parentThumb: "/library/metadata/100/thumb/14"
        Image: [{ type: "clearLogo", url: "/library/metadata/100/clearLogo/15" }]
        leafCount: 10, viewedLeafCount: 0
    }
end function

function episodeMd() as object
    return {
        ratingKey: "101", key: "/library/metadata/101", type: "episode", title: "Pilot", index: 1, parentIndex: 1
        parentRatingKey: "99", grandparentRatingKey: "100", grandparentTitle: "Show A", parentTitle: "Season 1"
        thumb: "/library/metadata/101/thumb/11"
        parentThumb: "/library/metadata/99/thumb/13"
        grandparentThumb: "/library/metadata/100/thumb/14"
        grandparentArt: "/library/metadata/100/art/12"
        Image: [{ type: "clearLogo", url: "/library/metadata/100/clearLogo/15" }]
        duration: 1800000
    }
end function

function movieMd() as object
    return {
        ratingKey: "200", key: "/library/metadata/200", type: "movie", title: "Movie A"
        thumb: "/library/metadata/200/thumb/21", art: "/library/metadata/200/art/22"
        Image: [{ type: "clearLogo", url: "/library/metadata/200/clearLogo/23" }]
        duration: 5400000
    }
end function

sub testShowImages(t as object)
    sh = PlexMap_item(showMd())
    eq(t, "show type", sh.Type, "Series")
    eq(t, "show primary tag", ImageUrl_primaryTag(sh), "/library/metadata/100/thumb/14")
    eq(t, "show backdrop tag", ImageUrl_backdropTag(sh), "/library/metadata/100/art/12")
    eq(t, "show logo tag", ImageUrl_tagOf(sh, "Logo"), "/library/metadata/100/clearLogo/15")
    eq(t, "show primary url", img(sh, sh.Id, "Primary", 300), photo("/library/metadata/100/thumb/14", 300))
    eq(t, "show backdrop url", img(sh, sh.Id, "Backdrop", 1280), photo("/library/metadata/100/art/12", 1280))
    eq(t, "show logo url", img(sh, sh.Id, "Logo", 600), photo("/library/metadata/100/clearLogo/15", 600))
end sub

sub testSeasonImages(t as object)
    se = PlexMap_item(seasonMd())
    eq(t, "season type", se.Type, "Season")
    eq(t, "season own poster", img(se, se.Id, "Primary", 300), photo("/library/metadata/99/thumb/13", 300))
    eq(t, "season series poster", img(se, se.SeriesId, "Primary", 300), photo("/library/metadata/100/thumb/14", 300))
    eq(t, "season series backdrop", img(se, se.ParentBackdropItemId, "Backdrop", 1280), photo("/library/metadata/100/art/12", 1280))
    eq(t, "season series logo", img(se, se.ParentLogoItemId, "Logo", 600), photo("/library/metadata/100/clearLogo/15", 600))
    eq(t, "season parent backdrop tag", ImageUrl_parentBackdropTag(se), "/library/metadata/100/art/12")
    eq(t, "season parent logo tag", ImageUrl_parentLogoTag(se), "/library/metadata/100/clearLogo/15")
    ' Seasons have no backdrop of their own: the screens use the series'.
    eq(t, "season own backdrop", ImageUrl_backdropTag(se), "")
end sub

sub testEpisodeImages(t as object)
    ep = PlexMap_item(episodeMd())
    eq(t, "episode type", ep.Type, "Episode")
    eq(t, "episode still", img(ep, ep.Id, "Primary", 400), photo("/library/metadata/101/thumb/11", 400))
    eq(t, "episode season poster", img(ep, ep.ParentThumbItemId, "Thumb", 300), photo("/library/metadata/99/thumb/13", 300))
    eq(t, "episode series poster", img(ep, ep.SeriesId, "Primary", 300), photo("/library/metadata/100/thumb/14", 300))
    eq(t, "episode series backdrop", img(ep, ep.ParentBackdropItemId, "Backdrop", 1280), photo("/library/metadata/100/art/12", 1280))
    eq(t, "episode series logo", img(ep, ep.ParentLogoItemId, "Logo", 600), photo("/library/metadata/100/clearLogo/15", 600))
    eq(t, "episode own backdrop", ImageUrl_backdropTag(ep), "")
    ' An episode without a clearLogo in Image[] has no logo at all, not a
    ' guessed one.
    md = episodeMd()
    md.Delete("Image")
    bare = PlexMap_item(md)
    eq(t, "episode no logo tag", ImageUrl_parentLogoTag(bare), "")
end sub

sub testMovieImages(t as object)
    mv = PlexMap_item(movieMd())
    eq(t, "movie poster", img(mv, mv.Id, "Primary", 300), photo("/library/metadata/200/thumb/21", 300))
    eq(t, "movie backdrop", img(mv, mv.Id, "Backdrop", 1280), photo("/library/metadata/200/art/22", 1280))
    eq(t, "movie logo", img(mv, mv.Id, "Logo", 600), photo("/library/metadata/200/clearLogo/23", 600))
end sub
