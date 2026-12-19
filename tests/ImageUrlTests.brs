' Off-device tests for source/utils/ImageUrl.bs, run by tests/run.js against
' the transpiled module (out/source/utils/ImageUrl.brs). A Jellyfin image url
' without &tag= never changes when the server replaces the image, so a cached
' copy of the old one keeps being shown; these pin that every builder carries
' the tag and that each tag is read off the right BaseItemDto field.

sub main()
    t = { passed: 0, failed: 0 }

    testBuilders(t)
    testWithTag(t)
    testOwnTags(t)
    testParentTags(t)
    testTagFor(t)
    testTmdbSized(t)
    testPlexImage(t)
    testPlexPath(t)
    testPlexTags(t)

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

' The 100 S1:E1-shaped episode, as /Users/{id}/Items/{id} returns it.
function episode() as object
    return {
        Id: "ep1"
        Type: "Episode"
        SeriesId: "show"
        ImageTags: { Primary: "epPrimaryTag" }
        BackdropImageTags: []
        ParentBackdropItemId: "show"
        ParentBackdropImageTags: ["showBackdropTag"]
        ParentLogoItemId: "show"
        ParentLogoImageTag: "showLogoTag"
        ParentThumbItemId: "show"
        ParentThumbImageTag: "showThumbTag"
        SeriesPrimaryImageTag: "showPrimaryTag"
    }
end function

function series() as object
    return {
        Id: "show"
        Type: "Series"
        ImageTags: { Primary: "showPrimaryTag", Logo: "showLogoTag", Thumb: "showThumbTag", Banner: "showBannerTag" }
        BackdropImageTags: ["showBackdropTag", "secondBackdrop"]
    }
end function

sub testBuilders(t as object)
    eq(t, "primary carries the tag", ImageUrl_primaryAt("http://s", "ep1", 1280, "abc"), "http://s/Items/ep1/Images/Primary?maxWidth=1280&quality=90&tag=abc")
    eq(t, "no tag is a plain url", ImageUrl_primaryAt("http://s", "ep1", 480), "http://s/Items/ep1/Images/Primary?maxWidth=480&quality=90")
    eq(t, "empty tag is a plain url", ImageUrl_primaryAt("http://s", "ep1", 480, ""), "http://s/Items/ep1/Images/Primary?maxWidth=480&quality=90")
    eq(t, "backdrop type and tag", ImageUrl_imageAt("http://s", "show", "Backdrop", 1280, "bd"), "http://s/Items/show/Images/Backdrop?maxWidth=1280&quality=90&tag=bd")
    eq(t, "logo type", ImageUrl_imageAt("http://s", "show", "Logo", 1240, "lg"), "http://s/Items/show/Images/Logo?maxWidth=1240&quality=90&tag=lg")
    eq(t, "logo by height", ImageUrl_logoTallAt("http://s", "show", 144, "lg"), "http://s/Items/show/Images/Logo?maxHeight=144&quality=90&tag=lg")
    ' A new tag is a new url: the whole point.
    eq(t, "a replaced image gets a new url", ImageUrl_primaryAt("http://s", "ep1", 1280, "old") <> ImageUrl_primaryAt("http://s", "ep1", 1280, "new"), true)
end sub

sub testWithTag(t as object)
    eq(t, "appends to an existing query", ImageUrl_withTag("http://s/x?maxHeight=144", "t1"), "http://s/x?maxHeight=144&tag=t1")
    eq(t, "invalid tag", ImageUrl_withTag("http://s/x?a=1", invalid), "http://s/x?a=1")
    eq(t, "non-string tag", ImageUrl_withTag("http://s/x?a=1", 5), "http://s/x?a=1")
end sub

sub testOwnTags(t as object)
    eq(t, "episode primary", ImageUrl_primaryTag(episode()), "epPrimaryTag")
    eq(t, "series logo", ImageUrl_tagOf(series(), "Logo"), "showLogoTag")
    eq(t, "series banner", ImageUrl_tagOf(series(), "Banner"), "showBannerTag")
    eq(t, "missing type", ImageUrl_tagOf(episode(), "Logo"), "")
    ' /Images/Backdrop serves the FIRST backdrop.
    eq(t, "first backdrop", ImageUrl_backdropTag(series()), "showBackdropTag")
    eq(t, "no backdrops", ImageUrl_backdropTag(episode()), "")
    eq(t, "no ImageTags field", ImageUrl_primaryTag({ Id: "x" }), "")
    eq(t, "not an item", ImageUrl_primaryTag(invalid), "")
end sub

sub testParentTags(t as object)
    eq(t, "series backdrop of an episode", ImageUrl_parentBackdropTag(episode()), "showBackdropTag")
    eq(t, "series poster of an episode", ImageUrl_seriesPrimaryTag(episode()), "showPrimaryTag")
    eq(t, "series logo of an episode", ImageUrl_parentLogoTag(episode()), "showLogoTag")
    eq(t, "no parent backdrop", ImageUrl_parentBackdropTag(series()), "")
    eq(t, "no series poster", ImageUrl_seriesPrimaryTag(series()), "")
    eq(t, "empty parent backdrop list", ImageUrl_parentBackdropTag({ ParentBackdropImageTags: [] }), "")
end sub

sub testTagFor(t as object)
    ep = episode()
    eq(t, "own primary", ImageUrl_tagFor(ep, "ep1", "Primary"), "epPrimaryTag")
    eq(t, "own backdrop (none)", ImageUrl_tagFor(ep, "ep1", "Backdrop"), "")
    eq(t, "series backdrop", ImageUrl_tagFor(ep, "show", "Backdrop"), "showBackdropTag")
    eq(t, "series thumb", ImageUrl_tagFor(ep, "show", "Thumb"), "showThumbTag")
    eq(t, "series logo", ImageUrl_tagFor(ep, "show", "Logo"), "showLogoTag")
    eq(t, "series poster", ImageUrl_tagFor(ep, "show", "Primary"), "showPrimaryTag")
    ' The item names no tag for its season or the series' Art: untagged.
    eq(t, "season backdrop unknown", ImageUrl_tagFor(ep, "season1", "Backdrop"), "")
    eq(t, "series art unknown", ImageUrl_tagFor(ep, "show", "Art"), "")
    eq(t, "series item's own backdrop", ImageUrl_tagFor(series(), "show", "Backdrop"), "showBackdropTag")
    eq(t, "no id", ImageUrl_tagFor(ep, invalid, "Primary"), "")
end sub

' A Watchlist title's TMDB art is asked for at the size it is drawn, not as
' the original (often 4K) file, which a low-end Roku would download and decode
' in full.
sub testTmdbSized(t as object)
    eq(t, "original backdrop becomes w1280", ImageUrl_tmdbSized("https://image.tmdb.org/t/p/original/abc.jpg", "w1280"), "https://image.tmdb.org/t/p/w1280/abc.jpg")
    eq(t, "original poster becomes w342", ImageUrl_tmdbSized("https://image.tmdb.org/t/p/original/p.jpg", "w342"), "https://image.tmdb.org/t/p/w342/p.jpg")
    eq(t, "a sized one is kept", ImageUrl_tmdbSized("https://image.tmdb.org/t/p/w780/abc.jpg", "w1280"), "https://image.tmdb.org/t/p/w780/abc.jpg")
    eq(t, "other hosts are kept", ImageUrl_tmdbSized("https://example.test/t/p/original/abc.jpg", "w1280"), "https://example.test/t/p/original/abc.jpg")
    eq(t, "empty", ImageUrl_tmdbSized("", "w1280"), "")
    eq(t, "invalid", ImageUrl_tmdbSized(invalid, "w1280"), "")
    ' The url comes from the server's Watchlist plugin: only an https image
    ' on the internet is fetched, never plain http or a local-network host.
    eq(t, "another provider over https", ImageUrl_tmdbSized("https://assets.fanart.example/p.jpg", "w342"), "https://assets.fanart.example/p.jpg")
    eq(t, "upper-case scheme", ImageUrl_tmdbSized("HTTPS://image.tmdb.org/t/p/original/p.jpg", "w342"), "HTTPS://image.tmdb.org/t/p/w342/p.jpg")
    eq(t, "plain http refused", ImageUrl_tmdbSized("http://image.tmdb.org/t/p/original/p.jpg", "w342"), "")
    eq(t, "local address refused", ImageUrl_tmdbSized("https://192.168.1.1/p.jpg", "w342"), "")
    eq(t, "local name refused", ImageUrl_tmdbSized("https://router.local/p.jpg", "w342"), "")
    eq(t, "single-label host refused", ImageUrl_tmdbSized("https://router/p.jpg", "w342"), "")
    eq(t, "user info hiding a local host", ImageUrl_tmdbSized("https://image.tmdb.org@10.0.0.1/t/p/original/p.jpg", "w342"), "")
    eq(t, "other scheme refused", ImageUrl_tmdbSized("file:///tmp/p.jpg", "w342"), "")
    eq(t, "relative refused", ImageUrl_tmdbSized("/t/p/original/p.jpg", "w342"), "")
end sub

' Plex artwork goes through the server's photo transcoder: the image's path
' (url-encoded) and the token ride in the query, because a Poster cannot send
' an X-Plex-Token header. The box is wide-limited, like Jellyfin's maxWidth.
sub testPlexImage(t as object)
    base = "https://10-0-0-5.0123abcd.plex.direct:32400"
    eq(t, "plex thumb", ImageUrl_plexAt(base, "TOKEN", "/library/metadata/42/thumb/1700000000", 440), base + "/photo/:/transcode?width=440&height=1760&url=%2Flibrary%2Fmetadata%2F42%2Fthumb%2F1700000000&X-Plex-Token=TOKEN")
    eq(t, "trailing slash on the server", ImageUrl_plexAt(base + "/", "TOKEN", "/library/metadata/42/art", 1280), base + "/photo/:/transcode?width=1280&height=5120&url=%2Flibrary%2Fmetadata%2F42%2Fart&X-Plex-Token=TOKEN")
    eq(t, "sized by height", ImageUrl_plexAt(base, "TOKEN", "/library/metadata/42/clearLogo/9", 1152, 144), base + "/photo/:/transcode?width=1152&height=144&url=%2Flibrary%2Fmetadata%2F42%2FclearLogo%2F9&X-Plex-Token=TOKEN")
    eq(t, "no path, no url", ImageUrl_plexAt(base, "TOKEN", "", 440), "")
    eq(t, "invalid path, no url", ImageUrl_plexAt(base, "TOKEN", invalid, 440), "")
    ' plex.tv's own people photos are public urls: used as they are, so the
    ' server token never travels with them.
    eq(t, "absolute url kept", ImageUrl_plexAt(base, "TOKEN", "https://metadata-static.example.test/p/abc.jpg", 200), "https://metadata-static.example.test/p/abc.jpg")
    eq(t, "no server, no url", ImageUrl_plexAt("", "TOKEN", "/library/metadata/42/thumb", 440), "")
end sub

' A builder handed an item id and a timestamp tag (or a whole Plex path from
' a Plex item's tag helpers) finds the image's path.
sub testPlexPath(t as object)
    eq(t, "primary with timestamp", ImageUrl_plexPath("42", "Primary", "1700000000"), "/library/metadata/42/thumb/1700000000")
    eq(t, "backdrop is art", ImageUrl_plexPath("42", "Backdrop", "17"), "/library/metadata/42/art/17")
    eq(t, "logo is clearLogo", ImageUrl_plexPath("42", "Logo", ""), "/library/metadata/42/clearLogo")
    eq(t, "thumb is thumb", ImageUrl_plexPath("42", "Thumb", "p"), "/library/metadata/42/thumb")
    eq(t, "a path tag is the path", ImageUrl_plexPath("42", "Primary", "/library/metadata/7/thumb/1"), "/library/metadata/7/thumb/1")
    eq(t, "a url tag is the url", ImageUrl_plexPath("42", "Primary", "https://x.test/a.jpg"), "https://x.test/a.jpg")
    eq(t, "no id", ImageUrl_plexPath("", "Primary", "1"), "")
    base = "http://s:32400"
    eq(t, "built at", ImageUrl_plexImageAt(base, "TOKEN", "42", "Backdrop", 1280, "17"), base + "/photo/:/transcode?width=1280&height=5120&url=%2Flibrary%2Fmetadata%2F42%2Fart%2F17&X-Plex-Token=TOKEN")
end sub

' A Plex item (it carries PlexThumb) answers its tag helpers with the image's
' own Plex path, so a season showing its show's poster, or an episode its
' show's art, asks for exactly that file. "Has an image" stays the tag test.
function plexEpisode() as object
    return {
        Id: "101"
        Type: "Episode"
        SeriesId: "100"
        SeasonId: "99"
        PlexThumb: "/library/metadata/101/thumb/11"
        PlexArt: "/library/metadata/100/art/12"
        PlexLogo: ""
        PlexParentThumb: "/library/metadata/99/thumb/13"
        PlexGrandparentThumb: "/library/metadata/100/thumb/14"
        PlexGrandparentArt: "/library/metadata/100/art/12"
        ImageTags: { Primary: "11" }
        BackdropImageTags: []
        ParentBackdropItemId: "100"
        ParentBackdropImageTags: ["12"]
        ParentThumbItemId: "99"
        ParentThumbImageTag: "13"
        SeriesPrimaryImageTag: "14"
        ParentLogoItemId: "100"
        ParentLogoImageTag: ""
    }
end function

function plexSeason() as object
    return {
        Id: "99"
        Type: "Season"
        SeriesId: "100"
        PlexThumb: "/library/metadata/100/thumb/14"
        PlexArt: "/library/metadata/100/art/12"
        PlexLogo: "/library/metadata/100/clearLogo/15"
        PlexParentThumb: "/library/metadata/100/thumb/14"
        PlexGrandparentThumb: ""
        PlexGrandparentArt: ""
        ImageTags: { Primary: "14" }
        BackdropImageTags: []
        ParentBackdropItemId: "100"
        ParentBackdropImageTags: ["12"]
        SeriesPrimaryImageTag: "14"
        ParentLogoItemId: "100"
        ParentLogoImageTag: "15"
    }
end function

sub testPlexTags(t as object)
    ep = plexEpisode()
    eq(t, "plex own primary", ImageUrl_primaryTag(ep), "/library/metadata/101/thumb/11")
    eq(t, "plex own backdrop (none)", ImageUrl_backdropTag(ep), "")
    eq(t, "plex own logo (none)", ImageUrl_tagOf(ep, "Logo"), "")
    eq(t, "plex series art of an episode", ImageUrl_parentBackdropTag(ep), "/library/metadata/100/art/12")
    eq(t, "plex series poster of an episode", ImageUrl_seriesPrimaryTag(ep), "/library/metadata/100/thumb/14")
    eq(t, "plex season poster of an episode", ImageUrl_tagFor(ep, "99", "Thumb"), "/library/metadata/99/thumb/13")
    eq(t, "plex tagFor series backdrop", ImageUrl_tagFor(ep, "100", "Backdrop"), "/library/metadata/100/art/12")
    se = plexSeason()
    ' A season without its own poster is drawn with the show's.
    eq(t, "plex season primary", ImageUrl_primaryTag(se), "/library/metadata/100/thumb/14")
    eq(t, "plex series poster of a season", ImageUrl_seriesPrimaryTag(se), "/library/metadata/100/thumb/14")
    eq(t, "plex series art of a season", ImageUrl_parentBackdropTag(se), "/library/metadata/100/art/12")
    eq(t, "plex series logo of a season", ImageUrl_parentLogoTag(se), "/library/metadata/100/clearLogo/15")
    eq(t, "plex tagFor logo", ImageUrl_tagFor(se, "100", "Logo"), "/library/metadata/100/clearLogo/15")
    ' Jellyfin items keep their tags.
    eq(t, "jellyfin untouched", ImageUrl_primaryTag(episode()), "epPrimaryTag")
end sub
