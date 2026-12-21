' Off-device tests for source/utils/DetailActions.bs, run by tests/run.js
' against the transpiled module. The detail screen's action row is Apple's:
' Play, Start Over, Shuffle, Trailer, Watched, More (#250); Go to Series,
' Go to Season N and the administrators' Add to Channel live in More (#246).

sub main()
    t = { passed: 0, failed: 0 }

    testEpisodeRow(t)
    testMovieAndSeriesRow(t)
    testSeasonRow(t)
    testPinnedRow(t)
    testEpisodeMore(t)
    testOtherMore(t)
    testSeasonChipMenu(t)
    testEpisodeSuffix(t)
    testAddToList(t)
    testNoFavorites(t)
    testMoreTail(t)
    testManageGates(t)
    testManageRequests(t)
    testManageOutcome(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

' Kinds (or labels) joined with "|", so a whole row compares in one line.
function kinds(defs as object) as string
    out = ""
    for each d in defs
        if out <> "" then out = out + "|"
        out = out + d.kind
    end for
    return out
end function

function labelsOf(defs as object) as string
    out = ""
    for each d in defs
        if out <> "" then out = out + "|"
        out = out + d.label
    end for
    return out
end function

sub testEpisodeRow(t as object)
    ' Series and Add to Channel left the row; an admin's row is the same.
    row = DetailActions_mainRow({ itemType: "Episode", hasSeries: true, seasonId: "s2", canAddToChannel: true })
    eq(t, "episode row", kinds(row), "play|markPlayed|more")
    eq(t, "episode row labels", labelsOf(row), "Play|Mark Watched|More")
    eq(t, "Play is primary", row[0].primary, true)

    row = DetailActions_mainRow({ itemType: "Episode", hasSeries: true, hasProgress: true, isPlayed: true })
    eq(t, "part-watched episode", labelsOf(row), "Resume|Start Over|Watched|More")
    eq(t, "Start Over starts from the beginning", row[1].kind, "startOver")
    eq(t, "Watched toggles off", row[2].kind, "markUnplayed")
    ' Apple offers no Trailer on an episode.
    row = DetailActions_mainRow({ itemType: "Episode", hasTrailer: true })
    eq(t, "no Trailer on an episode", kinds(row), "play|markPlayed|more")
end sub

sub testMovieAndSeriesRow(t as object)
    row = DetailActions_mainRow({ itemType: "Movie", hasTrailer: true, canAddToChannel: true, hasProgress: true })
    eq(t, "movie row: Play, Start Over, Trailer, Watched, More", kinds(row), "resume|startOver|trailer|markPlayed|more")

    ' Shuffle, Start Over and Trailer stay in the row on a series (#250);
    ' Add to Channel is in More.
    row = DetailActions_mainRow({ itemType: "Series", hasTrailer: true, canAddToChannel: true, hasProgress: true, epSuffix: " S1:E2" })
    eq(t, "series row", labelsOf(row), "Resume S1:E2|Start Over|Shuffle|Trailer|Mark Watched|More")
    row = DetailActions_mainRow({ itemType: "Series", epSuffix: " S1:E1" })
    eq(t, "unstarted series row", labelsOf(row), "Play S1:E1|Shuffle|Mark Watched|More")
    row = DetailActions_mainRow({ itemType: "Series", pinnedLabel: "Other", hasTrailer: true })
    eq(t, "pinned series cannot shuffle or trail", labelsOf(row), "Switch to Other|Mark Watched|More")
end sub

sub testSeasonRow(t as object)
    row = DetailActions_mainRow({ itemType: "Season", hasSeries: true, epSuffix: " S2:E6", seasonPlayed: false })
    eq(t, "season row", labelsOf(row), "Play S2:E6|Mark Season Watched|Series")
    eq(t, "season row kinds", kinds(row), "play|seasonWatch|series")

    row = DetailActions_mainRow({ itemType: "Season", hasSeries: true, epSuffix: " S2:E1", seasonPlayed: true })
    eq(t, "fully watched season flips the toggle", labelsOf(row), "Play S2:E1|Mark Season Unwatched|Series")

    row = DetailActions_mainRow({ itemType: "Season", hasSeries: true, epSuffix: " S2:E3", hasProgress: true })
    eq(t, "season resumes", row[0].label, "Resume S2:E3")
    eq(t, "no Start Over on a season", row[1].kind, "seasonWatch")

    ' Neither More nor Trailer nor Add to Channel on the Season page.
    row = DetailActions_mainRow({ itemType: "Season", hasSeries: true, hasTrailer: true, canAddToChannel: true })
    eq(t, "season page is the mockup's row only", kinds(row), "play|seasonWatch|series")
end sub

sub testPinnedRow(t as object)
    row = DetailActions_mainRow({ itemType: "Movie", pinnedLabel: "Other", hasTrailer: true })
    eq(t, "pinned title switches servers, no trailer", labelsOf(row), "Switch to Other|Mark Watched|More")
end sub

sub testEpisodeMore(t as object)
    items = DetailActions_moreItems({ itemType: "Episode", hasSeries: true, seasonId: "s2", seasonNumber: 2, canAddToChannel: true })
    eq(t, "admin episode More", labelsOf(items), "Go to Series|Go to Season 2|Add to Channel|Add to Favorites|File Info")
    eq(t, "admin episode More kinds", kinds(items), "series|season|addToChannel|favorite|fileInfo")

    items = DetailActions_moreItems({ itemType: "Episode", hasSeries: true, seasonId: "s2", seasonNumber: 2, canAddToChannel: false, isFavorite: true })
    eq(t, "non-admin episode More", labelsOf(items), "Go to Series|Go to Season 2|Remove from Favorites|File Info")

    items = DetailActions_moreItems({ itemType: "Episode", hasSeries: true, seasonId: "s0", seasonNumber: 0 })
    eq(t, "season 0 is Specials", items[1].label, "Go to Specials")

    items = DetailActions_moreItems({ itemType: "Episode", hasSeries: false })
    eq(t, "no series or season known", labelsOf(items), "Add to Favorites|File Info")
end sub

sub testOtherMore(t as object)
    eq(t, "admin movie More", labelsOf(DetailActions_moreItems({ itemType: "Movie", canAddToChannel: true })), "Add to Channel|Add to Favorites|File Info")
    eq(t, "movie More", labelsOf(DetailActions_moreItems({ itemType: "Movie" })), "Add to Favorites|File Info")
    eq(t, "admin series More has no Shuffle", labelsOf(DetailActions_moreItems({ itemType: "Series", canAddToChannel: true })), "Add to Channel|Add to Favorites|File Info")
    ' Seerr says aired seasons are missing: offer to request them (Apple's
    ' SeerrMissingSeasonsOffer).
    eq(t, "series missing seasons", labelsOf(DetailActions_moreItems({ itemType: "Series", missingSeasons: true })), "Request Missing Seasons|Add to Favorites|File Info")
    eq(t, "not for another server's series", labelsOf(DetailActions_moreItems({ itemType: "Series", missingSeasons: true, pinnedLabel: "Other" })), "Add to Favorites|File Info")
    eq(t, "not for a movie", labelsOf(DetailActions_moreItems({ itemType: "Movie", missingSeasons: true })), "Add to Favorites|File Info")
end sub

sub testSeasonChipMenu(t as object)
    eq(t, "chip menu", labelsOf(DetailActions_seasonChipMenu(false)), "Open Season|Mark Season Watched")
    eq(t, "chip menu, season watched", labelsOf(DetailActions_seasonChipMenu(true)), "Open Season|Mark Season Unwatched")
end sub

sub testEpisodeSuffix(t as object)
    eq(t, "suffix", DetailActions_episodeSuffix({ ParentIndexNumber: 2, IndexNumber: 6 }), " S2:E6")
    eq(t, "no index, no suffix", DetailActions_episodeSuffix({ ParentIndexNumber: 2 }), "")
    eq(t, "no episode", DetailActions_episodeSuffix(invalid), "")
end sub

' Shared lists: Add to List is a main-row button right before More on movie,
' series and episode pages, never a More entry.
sub testAddToList(t as object)
    row = DetailActions_mainRow({ itemType: "Movie", hasTrailer: true, canAddToList: true })
    eq(t, "movie: Add to List before More", kinds(row), "play|trailer|markPlayed|addToList|more")
    eq(t, "its label", row[3].label, "Add to List")
    eq(t, "not primary", row[3].primary, false)
    row = DetailActions_mainRow({ itemType: "Series", epSuffix: " S1:E1", canAddToList: true })
    eq(t, "series row", labelsOf(row), "Play S1:E1|Shuffle|Mark Watched|Add to List|More")
    row = DetailActions_mainRow({ itemType: "Episode", isPlayed: true, canAddToList: true })
    eq(t, "episode row", kinds(row), "play|markUnplayed|addToList|more")
    ' Another server's title: the lists belong to the active one.
    row = DetailActions_mainRow({ itemType: "Movie", pinnedLabel: "Other", canAddToList: true })
    eq(t, "pinned: no Add to List", kinds(row), "switchServer|markPlayed|more")
    ' The Season page keeps its mockup row.
    row = DetailActions_mainRow({ itemType: "Season", hasSeries: true, canAddToList: true })
    eq(t, "season: no Add to List", kinds(row), "play|seasonWatch|series")
    more = DetailActions_moreItems({ itemType: "Movie", canAddToList: true })
    has = false
    for each it in more
        if it.kind = "addToList" then has = true
    end for
    eq(t, "not in More", has, false)
end sub

' Plex has no favourites: More leaves the entry out. Absent means offered.
sub testNoFavorites(t as object)
    more = DetailActions_moreItems({ itemType: "Movie", canFavorite: false })
    has = false
    for each it in more
        if it.kind = "favorite" then has = true
    end for
    eq(t, "no favourite on plex", has, false)
    more = DetailActions_moreItems({ itemType: "Movie" })
    eq(t, "favourite by default", kinds(more), "favorite|fileInfo")
end sub

' Apple's More tail after Favorites: Full Overview (with an overview), File
' Info (always), Refresh Metadata, Delete -- in that order, on every type.
sub testMoreTail(t as object)
    items = DetailActions_moreItems({ itemType: "Movie", hasOverview: true, canRefresh: true, canDelete: true })
    eq(t, "full tail", labelsOf(items), "Add to Favorites|Full Overview|File Info|Refresh Metadata|Delete")
    eq(t, "full tail kinds", kinds(items), "favorite|fullOverview|fileInfo|refreshMetadata|deleteItem")
    items = DetailActions_moreItems({ itemType: "Episode", hasSeries: true, seasonId: "s1", seasonNumber: 1, canAddToChannel: true, hasOverview: true, canRefresh: true, canDelete: true })
    eq(t, "admin episode, navigation first", labelsOf(items), "Go to Series|Go to Season 1|Add to Channel|Add to Favorites|Full Overview|File Info|Refresh Metadata|Delete")
    ' No overview, no Full Overview; a viewer without rights sees File Info only.
    eq(t, "viewer", kinds(DetailActions_moreItems({ itemType: "Series" })), "favorite|fileInfo")
    ' Delete without Refresh: a user allowed to delete who is not an admin.
    eq(t, "deleter", kinds(DetailActions_moreItems({ itemType: "Movie", canFavorite: false, canDelete: true })), "fileInfo|deleteItem")
    eq(t, "season page More", kinds(DetailActions_moreItems({ itemType: "Season", hasOverview: true, canRefresh: true })), "favorite|fullOverview|fileInfo|refreshMetadata")
end sub

sub testManageGates(t as object)
    ' Refresh: administrators of a server that has it (not Plex).
    eq(t, "refresh admin", DetailActions_canRefreshMetadata(true, true), true)
    eq(t, "refresh non-admin", DetailActions_canRefreshMetadata(true, false), false)
    eq(t, "refresh unknown admin flag", DetailActions_canRefreshMetadata(true, invalid), false)
    eq(t, "refresh plex admin", DetailActions_canRefreshMetadata(false, true), false)
    ' Delete: the server's CanDelete for this user decides, admin or not.
    eq(t, "delete allowed", DetailActions_canDeleteItem(true, { Id: "a", CanDelete: true }), true)
    eq(t, "delete refused", DetailActions_canDeleteItem(true, { Id: "a", CanDelete: false }), false)
    eq(t, "delete not sent", DetailActions_canDeleteItem(true, { Id: "a" }), false)
    eq(t, "delete plex", DetailActions_canDeleteItem(false, { Id: "a", CanDelete: true }), false)
    eq(t, "delete no item", DetailActions_canDeleteItem(true, invalid), false)
end sub

sub testManageRequests(t as object)
    eq(t, "refresh path", DetailActions_refreshMetadataPath("abc"), "/Items/abc/Refresh?Recursive=true&MetadataRefreshMode=FullRefresh&ImageRefreshMode=FullRefresh")
    eq(t, "delete path", DetailActions_deleteItemPath("abc"), "/Items/abc")
    eq(t, "refresh path escapes the id", Left(DetailActions_refreshMetadataPath("a/b?c"), 24), "/Items/a%2Fb%3Fc/Refresh")
    eq(t, "delete path escapes the id", DetailActions_deleteItemPath("a/b?c"), "/Items/a%2Fb%3Fc")
    eq(t, "deleted", DetailActions_manageResultMessage("deleteItem", 204), "Item deleted")
    eq(t, "delete refused", DetailActions_manageResultMessage("deleteItem", 403), "This server doesn't allow you to delete this.")
    eq(t, "delete timeout", DetailActions_manageResultMessage("deleteItem", 0), "Failed to delete")
    eq(t, "refresh started", DetailActions_manageResultMessage("refreshMetadata", 204), "Metadata refresh started")
    eq(t, "refresh refused", DetailActions_manageResultMessage("refreshMetadata", 401), "Only an administrator can refresh metadata.")
    eq(t, "refresh failed", DetailActions_manageResultMessage("refreshMetadata", 500), "Failed to refresh metadata")
end sub

' The server's answer to Delete / Refresh Metadata: only a delete that worked
' leaves the screen; a failure never does.
sub testManageOutcome(t as object)
    eq(t, "a delete that worked closes", DetailActions_manageOutcome("deleteItem", true, true), "close")
    eq(t, "even if the item moved on", DetailActions_manageOutcome("deleteItem", true, false), "close")
    eq(t, "a failed delete stays", DetailActions_manageOutcome("deleteItem", false, true), "none")
    eq(t, "a refresh of the item on screen re-reads it", DetailActions_manageOutcome("refreshMetadata", true, true), "refresh")
    eq(t, "a refresh of another item does nothing", DetailActions_manageOutcome("refreshMetadata", true, false), "none")
    eq(t, "a failed refresh does nothing", DetailActions_manageOutcome("refreshMetadata", false, true), "none")
end sub
