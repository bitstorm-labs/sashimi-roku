' Off-device tests for source/utils/LibraryView.bs (#140), run by tests/run.js
' against the transpiled module. The modes, their keys and the Info List line
' are the Apple client's (LibraryViewModeTests): Poster until a library is
' given another, an unknown stored key falls back to Poster, only the list
' modes are rows, and the line leaves out what the item does not have. Big
' List and Banner are the issue's two further modes, after Apple's four.

sub main()
    t = { passed: 0, failed: 0 }

    testModes(t)
    testStoreKey(t)
    testLayout(t)
    testImageChoice(t)
    testInfoLine(t)
    testRowBits(t)
    testMenu(t)
    testEnableImageTypes(t)
    testSwitch(t)
    testStaleAnswers(t)
    testRefresh(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else if GetInterface(actual, "ifString") <> invalid and GetInterface(expected, "ifString") <> invalid and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

sub near(t as object, name as string, actual as dynamic, expected as float)
    if Abs(actual - expected) < 0.0001
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

function joined(a as object) as string
    out = ""
    for each s in a
        if out <> "" then out += ","
        out += s
    end for
    return out
end function

sub testModes(t as object)
    eq(t, "Apple's four modes in Apple's order, then Big List and Banner", joined(LibraryView_all()), "poster,thumbnails,infoList,list,bigList,banner")
    eq(t, "Big List label", LibraryView_label("bigList"), "Big List")
    eq(t, "Banner label", LibraryView_label("banner"), "Banner")
    eq(t, "a stored Big List reads back", LibraryView_fromKey("bigList"), "bigList")
    eq(t, "a stored Banner reads back", LibraryView_fromKey("banner"), "banner")
    eq(t, "Big List is rows", LibraryView_isList("bigList"), true)
    eq(t, "Banner is art, not text rows", LibraryView_isList("banner"), false)
    eq(t, "Poster label", LibraryView_label("poster"), "Poster")
    eq(t, "Thumbnails label", LibraryView_label("thumbnails"), "Thumbnails")
    eq(t, "Info List label", LibraryView_label("infoList"), "Info List")
    eq(t, "List label", LibraryView_label("list"), "List")

    eq(t, "nothing stored is Poster", LibraryView_fromKey(""), "poster")
    eq(t, "invalid is Poster", LibraryView_fromKey(invalid), "poster")
    eq(t, "an unknown stored mode falls back to Poster", LibraryView_fromKey("wall"), "poster")
    eq(t, "a non-string is Poster", LibraryView_fromKey(3), "poster")
    eq(t, "a stored mode reads back", LibraryView_fromKey("infoList"), "infoList")
    eq(t, "keys are case-sensitive like Apple's rawValues", LibraryView_fromKey("InfoList"), "poster")

    eq(t, "Info List is rows", LibraryView_isList("infoList"), true)
    eq(t, "List is rows", LibraryView_isList("list"), true)
    eq(t, "Poster is a grid", LibraryView_isList("poster"), false)
    eq(t, "Thumbnails is a grid", LibraryView_isList("thumbnails"), false)
end sub

sub testStoreKey(t as object)
    eq(t, "per user per library", LibraryView_storeKey("u1", "movies"), "u1.movies")
    eq(t, "another library, its own key", LibraryView_storeKey("u1", "shows") <> LibraryView_storeKey("u1", "movies"), true)
    eq(t, "another user, its own key", LibraryView_storeKey("u2", "movies") <> LibraryView_storeKey("u1", "movies"), true)
    eq(t, "no library, nothing to store under", LibraryView_storeKey("u1", ""), "")
    eq(t, "no user, nothing to store under", LibraryView_storeKey("", "movies"), "")
    eq(t, "invalid ids", LibraryView_storeKey(invalid, invalid), "")
end sub

' Every mode fills the same 1590px-wide box the poster grid always had.
function rowWidth(g as object) as integer
    return g.numColumns * g.itemSize[0] + (g.numColumns - 1) * g.itemSpacing[0]
end function

sub testLayout(t as object)
    p = LibraryView_layout("poster", false)
    eq(t, "poster: the existing grid", p.component, "GridItem")
    eq(t, "poster: six across", p.numColumns, 6)
    eq(t, "poster: 240x380 cells", p.itemSize[0] * 1000 + p.itemSize[1], 240380)
    eq(t, "poster: art asked for at 210", p.imageWidth, 210)
    eq(t, "poster: 1590 wide", rowWidth(p), 1590)

    y = LibraryView_layout("poster", true)
    eq(t, "YouTube poster: channel cells", y.itemSize[1], 300)
    eq(t, "YouTube poster: art at 400", y.imageWidth, 400)

    th = LibraryView_layout("thumbnails", false)
    eq(t, "thumbnails: wide card component", th.component, "LibraryThumbItem")
    eq(t, "thumbnails: four across", th.numColumns, 4)
    eq(t, "thumbnails: 1590 wide", rowWidth(th), 1590)
    eq(t, "thumbnails: the card is 16:9", Int(th.imageWidth * 9 / 16 + 0.5), th.imageHeight)
    eq(t, "thumbnails: card plus 15px insets fills the cell", th.imageWidth + 30, th.itemSize[0])

    il = LibraryView_layout("infoList", false)
    eq(t, "info list: row component", il.component, "LibraryRowItem")
    eq(t, "info list: one column", il.numColumns, 1)
    eq(t, "info list: 1590 wide", rowWidth(il), 1590)
    eq(t, "info list: a 2:3 cover", il.imageWidth * 3, il.imageHeight * 2)
    eq(t, "info list: the cover fits the row", il.imageHeight < il.itemSize[1], true)

    l = LibraryView_layout("list", false)
    eq(t, "list: row component", l.component, "LibraryRowItem")
    eq(t, "list: no art", l.imageWidth, 0)
    eq(t, "list: denser than info list", l.itemSize[1] < il.itemSize[1], true)
    eq(t, "list: more rows on screen", l.numRows > il.numRows, true)

    bl = LibraryView_layout("bigList", false)
    eq(t, "big list: row component", bl.component, "LibraryRowItem")
    eq(t, "big list: one column", bl.numColumns, 1)
    eq(t, "big list: 1590 wide", rowWidth(bl), 1590)
    eq(t, "big list: taller rows than info list", bl.itemSize[1] > il.itemSize[1], true)
    eq(t, "big list: a bigger cover than info list", bl.imageWidth > il.imageWidth, true)
    eq(t, "big list: a 2:3 cover", bl.imageWidth * 3, bl.imageHeight * 2)
    eq(t, "big list: the cover fits the row", bl.imageHeight < bl.itemSize[1], true)

    bn = LibraryView_layout("banner", false)
    eq(t, "banner: banner component", bn.component, "LibraryBannerItem")
    eq(t, "banner: one per row", bn.numColumns, 1)
    eq(t, "banner: 1590 wide", rowWidth(bn), 1590)
    eq(t, "banner: card plus 15px insets fills the cell", bn.imageWidth + 30, bn.itemSize[0])
    eq(t, "banner: banner-shaped (5:1 to 6.5:1)", bn.imageWidth >= bn.imageHeight * 5 and bn.imageWidth <= bn.imageHeight * 6.5, true)
    eq(t, "banner: art asked for at the card's width", bn.imageWidth, 1560)

    ' The new modes' rows end above the bottom of a 1080 screen from y 120.
    ' (Poster keeps the grid it always had, whose third row runs off the
    ' bottom edge as a hint that there is more.)
    for each mode in ["thumbnails", "infoList", "list", "bigList", "banner"]
        g = LibraryView_layout(mode, false)
        h = g.numRows * g.itemSize[1] + (g.numRows - 1) * g.itemSpacing[1]
        eq(t, mode + ": fits under the header", 120 + h <= 1040, true)
    end for

    eq(t, "an unknown mode lays out as Poster", LibraryView_layout("wall", false).component, "GridItem")
end sub

sub testImageChoice(t as object)
    full = ParseJson("{""Id"":""m"",""ImageTags"":{""Primary"":""p1"",""Thumb"":""t1""},""BackdropImageTags"":[""b1"",""b2""]}")
    noThumb = ParseJson("{""Id"":""m"",""ImageTags"":{""Primary"":""p1""},""BackdropImageTags"":[""b1""]}")
    posterOnly = ParseJson("{""Id"":""m"",""ImageTags"":{""Primary"":""p1""},""BackdropImageTags"":[]}")
    bare = ParseJson("{""Id"":""m""}")

    c = LibraryView_imageChoice(full, "thumbnails")
    eq(t, "thumbnails take Thumb first", c.imageType, "Thumb")
    eq(t, "with its tag", c.tag, "t1")
    c = LibraryView_imageChoice(noThumb, "thumbnails")
    eq(t, "then the first backdrop, not the poster", c.imageType, "Backdrop")
    eq(t, "the first backdrop's tag", c.tag, "b1")
    eq(t, "then the poster", LibraryView_imageChoice(posterOnly, "thumbnails").imageType, "Primary")
    eq(t, "no art: a title card, no request", LibraryView_imageChoice(bare, "thumbnails").imageType, "")

    eq(t, "poster mode draws Primary even with a Thumb", LibraryView_imageChoice(full, "poster").imageType, "Primary")
    eq(t, "info list cover is Primary", LibraryView_imageChoice(full, "infoList").tag, "p1")
    eq(t, "list draws no art", LibraryView_imageChoice(full, "list").imageType, "")
    eq(t, "poster with no art", LibraryView_imageChoice(bare, "poster").imageType, "")
    eq(t, "not an item", LibraryView_imageChoice(invalid, "poster").imageType, "")
    eq(t, "big list cover is Primary", LibraryView_imageChoice(full, "bigList").imageType, "Primary")
    eq(t, "poster art carries no title over it", LibraryView_imageChoice(full, "poster").titleOver, false)

    banner = ParseJson("{""Id"":""s"",""ImageTags"":{""Primary"":""p1"",""Thumb"":""t1"",""Banner"":""n1""},""BackdropImageTags"":[""b1""]}")
    c = LibraryView_imageChoice(banner, "banner")
    eq(t, "banner mode takes the Banner", c.imageType, "Banner")
    eq(t, "with its tag", c.tag, "n1")
    eq(t, "a banner has its title in it", c.titleOver, false)
    c = LibraryView_imageChoice(full, "banner")
    eq(t, "no banner: the backdrop", c.imageType, "Backdrop")
    eq(t, "no banner: the title goes over it", c.titleOver, true)
    thumbOnly = ParseJson("{""Id"":""m"",""ImageTags"":{""Primary"":""p1"",""Thumb"":""t1""}}")
    c = LibraryView_imageChoice(thumbOnly, "banner")
    eq(t, "no banner or backdrop: the thumb", c.imageType, "Thumb")
    eq(t, "the title over the thumb", c.titleOver, true)
    c = LibraryView_imageChoice(posterOnly, "banner")
    eq(t, "only a poster: a title card, never a cropped poster", c.imageType, "")
    eq(t, "the title card shows the title", c.titleOver, true)
    plex = ParseJson("{""Id"":""1"",""PlexThumb"":""/t"",""PlexArt"":""/a"",""ImageTags"":{""Primary"":""9"",""Banner"":""9"",""Backdrop"":""9""},""BackdropImageTags"":[""9""]}")
    c = LibraryView_imageChoice(plex, "banner")
    eq(t, "Plex: its art, not a banner", c.imageType, "Backdrop")
    eq(t, "Plex: the title over the art", c.titleOver, true)
end sub

sub testInfoLine(t as object)
    ' Apple's vector: Arrival, 2016, 116 minutes, 7.94.
    full = ParseJson("{""Id"":""m"",""Name"":""Arrival"",""Type"":""Movie"",""ProductionYear"":2016,""RunTimeTicks"":69600000000,""CommunityRating"":7.94}")
    dot = " " + Chr(183) + " "
    eq(t, "year, runtime, rating", LibraryView_infoLine(full), "2016" + dot + "1h 56m" + dot + "7.9")
    eq(t, "nothing known, empty line", LibraryView_infoLine(ParseJson("{""Id"":""x"",""Name"":""X"",""Type"":""Movie""}")), "")
    eq(t, "year only", LibraryView_infoLine(ParseJson("{""Id"":""y"",""ProductionYear"":1999}")), "1999")
    eq(t, "runtime and rating, no year", LibraryView_infoLine(ParseJson("{""RunTimeTicks"":28800000000,""CommunityRating"":8}")), "48m" + dot + "8.0")
    eq(t, "not an item", LibraryView_infoLine(invalid), "")

    eq(t, "an hour exactly", LibraryView_runtime(ParseJson("36000000000")), "1h 0m")
    eq(t, "under a minute rounds down to 0m", LibraryView_runtime(ParseJson("100000000")), "0m")
    eq(t, "no runtime", LibraryView_runtime(0), "")
    eq(t, "invalid runtime", LibraryView_runtime(invalid), "")
    eq(t, "rating rounds half up", LibraryView_oneDecimal(6.95), "7.0")
end sub

sub testRowBits(t as object)
    eq(t, "year text", LibraryView_year(ParseJson("{""ProductionYear"":2016}")), "2016")
    eq(t, "no year", LibraryView_year(ParseJson("{}")), "")
    eq(t, "played", LibraryView_played(ParseJson("{""UserData"":{""Played"":true}}")), true)
    eq(t, "not played", LibraryView_played(ParseJson("{""UserData"":{""Played"":false}}")), false)
    eq(t, "no user data", LibraryView_played(ParseJson("{}")), false)
    near(t, "progress from PlayedPercentage", LibraryView_progress(ParseJson("{""UserData"":{""PlayedPercentage"":42.5}}")), 0.425)
    near(t, "watched shows no bar", LibraryView_progress(ParseJson("{""UserData"":{""Played"":true,""PlayedPercentage"":42.5}}")), 0.0)
    near(t, "not started", LibraryView_progress(ParseJson("{""UserData"":{}}")), 0.0)
    near(t, "capped at the end", LibraryView_progress(ParseJson("{""UserData"":{""PlayedPercentage"":130}}")), 1.0)
end sub

sub testMenu(t as object)
    eq(t, "root button names the current mode", LibraryView_menuButton("infoList"), "View: Info List")
    eq(t, "root button with nothing stored", LibraryView_menuButton(""), "View: Poster")
    eq(t, "root button for Banner", LibraryView_menuButton("banner"), "View: Banner")

    b = LibraryView_menuButtons("thumbnails")
    eq(t, "six modes and Cancel", b.count(), 7)
    eq(t, "Apple's four first", b[3], "List")
    eq(t, "then Big List", b[4], "Big List")
    eq(t, "then Banner", b[5], "Banner")
    eq(t, "Cancel last", b[6], "Cancel")
    eq(t, "the current mode is ticked", b[1], "Thumbnails  " + Chr(10003))
    eq(t, "the others are not", b[0], "Poster")

    eq(t, "button 0 picks Poster", LibraryView_pick(0), "poster")
    eq(t, "button 2 picks Info List", LibraryView_pick(2), "infoList")
    eq(t, "button 3 picks List", LibraryView_pick(3), "list")
    eq(t, "button 4 picks Big List", LibraryView_pick(4), "bigList")
    eq(t, "button 5 picks Banner", LibraryView_pick(5), "banner")
    eq(t, "Cancel picks nothing", LibraryView_pick(6), "")
    eq(t, "no button picks nothing", LibraryView_pick(-1), "")
    eq(t, "invalid picks nothing", LibraryView_pick(invalid), "")
end sub

' Jellyfin returns ImageTags only for the types a request names in
' EnableImageTypes, so the library's item request must name every type a
' mode can draw, or that mode never sees its art (Banner did, at first).
sub testEnableImageTypes(t as object)
    types = LibraryView_enableImageTypes()
    eq(t, "the library request's image types", types, "Primary,Backdrop,Thumb,Banner")
    listed = {}
    for each part in types.Split(",")
        listed[part] = true
    end for
    every = ParseJson("{""Id"":""s"",""ImageTags"":{""Primary"":""p"",""Thumb"":""t"",""Banner"":""n""},""BackdropImageTags"":[""b""]}")
    noBannerThumb = ParseJson("{""Id"":""s"",""ImageTags"":{""Primary"":""p""},""BackdropImageTags"":[""b""]}")
    for each mode in LibraryView_all()
        for each item in [every, noBannerThumb]
            c = LibraryView_imageChoice(item, mode)
            if c.imageType <> "" then eq(t, mode + " draws " + c.imageType + ", which the request asks for", listed.DoesExist(c.imageType), true)
        end for
    end for
end sub

' A View pick rebuilds the grid only for a real change, and focus goes back
' to the same title in the new grid.
sub testSwitch(t as object)
    eq(t, "Poster to Thumbnails switches", LibraryView_switchTo("poster", "thumbnails"), "thumbnails")
    eq(t, "Thumbnails back to Poster switches", LibraryView_switchTo("thumbnails", "poster"), "poster")
    eq(t, "Banner to Big List switches", LibraryView_switchTo("banner", "bigList"), "bigList")
    eq(t, "the mode already on screen does nothing", LibraryView_switchTo("list", "list"), "")
    eq(t, "nothing stored reads as Poster, so Poster does nothing", LibraryView_switchTo("", "poster"), "")
    eq(t, "Cancel does nothing", LibraryView_switchTo("poster", ""), "")
    eq(t, "an unknown mode does nothing", LibraryView_switchTo("poster", "wall"), "")
    eq(t, "invalid does nothing", LibraryView_switchTo("poster", invalid), "")

    eq(t, "focus stays on the focused title", LibraryView_focusAfterSwitch(37, false, -1, 50), 37)
    eq(t, "the released grid's title when artwork was released", LibraryView_focusAfterSwitch(0, true, 12, 50), 12)
    eq(t, "the first title needs no jump", LibraryView_focusAfterSwitch(0, false, -1, 50), -1)
    eq(t, "an index past the loaded pages is stale", LibraryView_focusAfterSwitch(60, false, -1, 50), -1)
    eq(t, "an empty grid has nothing to focus", LibraryView_focusAfterSwitch(-1, false, -1, 0), -1)
    eq(t, "invalid focus", LibraryView_focusAfterSwitch(invalid, false, -1, 50), -1)
end sub

' A page or refresh from before a new sort, filter or letter is dropped.
sub testStaleAnswers(t as object)
    ctx = LibraryView_answerContext("", 3)
    eq(t, "current page", LibraryView_isCurrentAnswer(ctx, 3), true)
    eq(t, "page from the old sort", LibraryView_isCurrentAnswer(ctx, 4), false)
    eq(t, "page kind", LibraryView_answerKind(ctx), "")
    r = LibraryView_answerContext("refresh", 12)
    eq(t, "refresh kind", LibraryView_answerKind(r), "refresh")
    eq(t, "refresh current", LibraryView_isCurrentAnswer(r, 12), true)
    eq(t, "refresh gen 1 vs 12", LibraryView_isCurrentAnswer(LibraryView_answerContext("refresh", 1), 12), false)
    ' Shuffle's own context carries no generation and never reaches here.
    eq(t, "no generation", LibraryView_isCurrentAnswer("shuffle", 0), false)
    eq(t, "missing context", LibraryView_isCurrentAnswer(invalid, 0), false)
end sub

' The re-entry refresh asks for the first pages only and patches them in.
sub testRefresh(t as object)
    eq(t, "small library whole", LibraryView_refreshLimit(50), 50)
    eq(t, "long browse capped", LibraryView_refreshLimit(1500), 200)
    loaded = ["a", "b", "c", "d"]
    eq(t, "same titles patch", LibraryView_refreshPatchable(loaded, 4, ["a", "b", "c", "d"], 4), true)
    ' A capped refresh of a longer grid: its first items, in order.
    eq(t, "prefix of a long grid", LibraryView_refreshPatchable(["a", "b"], 1500, ["a", "b"], 2), true)
    eq(t, "order changed", LibraryView_refreshPatchable(loaded, 4, ["b", "a", "c", "d"], 4), false)
    eq(t, "new title on top", LibraryView_refreshPatchable(loaded, 4, ["z", "a", "b", "c"], 4), false)
    ' The last title went away: the grid would keep it.
    eq(t, "title removed", LibraryView_refreshPatchable(loaded, 4, ["a", "b", "c"], 4), false)
    eq(t, "missing id", LibraryView_refreshPatchable(["", "b"], 2, ["", "b"], 2), false)
end sub
