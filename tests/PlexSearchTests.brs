' Off-device tests for source/utils/PlexSearch.bs: a Plex server's search
' keeps only titles that match the query. /hubs/search also answers with
' titles related by a person, genre or fuzzy spelling (a device search for
' "batman" brought back The Martian and a Jurassic title), and an episode
' hub; Jellyfin's search matches names of movies and series only.

sub main()
    t = { passed: 0, failed: 0 }

    batman = { Hub: [
        { type: "movie", Metadata: [
            md("1", "The Batman", invalid)
            md("2", "The Martian", "actor")
            md("3", "Batman Begins", invalid)
            md("4", "Jurassic World", "genre")
            md("5", "LEGO Batman Movie", invalid)
        ] }
        { type: "show", Metadata: [md("6", "Batman: The Animated Series", invalid), md("7", "Gotham", "character")] }
        { type: "episode", Metadata: [md("8", "Batman Returns Again", invalid)] }
        { type: "actor", Directory: [{ tag: "Someone" }] }
    ] }
    r = PlexSearch_matching(batman, "batman")
    eq(t, "movie and show hubs only", r.Hub.Count(), 2)
    eq(t, "unrelated movies dropped", ids(r.Hub[0]), "1,3,5")
    eq(t, "unrelated show dropped", ids(r.Hub[1]), "6")
    eq(t, "hub types kept", r.Hub[0].type + "/" + r.Hub[1].type, "movie/show")

    ' Folded comparison: case, accents, punctuation and spacing ignored.
    accents = { Hub: [{ type: "movie", Metadata: [md("1", "Amélie", invalid), md("2", "Spider-Man: No Way Home", invalid)] }] }
    eq(t, "accents fold", ids(PlexSearch_matching(accents, "amelie").Hub[0]), "1")
    eq(t, "punctuation and spacing fold", ids(PlexSearch_matching(accents, "spiderman").Hub[0]), "2")
    eq(t, "query punctuation folds", ids(PlexSearch_matching(accents, "Spider Man").Hub[0]), "2")
    eq(t, "every word, any order", ids(PlexSearch_matching(accents, "home spider").Hub[0]), "2")
    eq(t, "a missing word fails", ids(PlexSearch_matching(accents, "spider house").Hub[0]), "")

    ' Original and sort titles count, as a name match would.
    orig = { Hub: [{ type: "movie", Metadata: [{ ratingKey: "9", type: "movie", title: "Spirited Away", originalTitle: "Sen to Chihiro no Kamikakushi" }] }] }
    eq(t, "original title matches", ids(PlexSearch_matching(orig, "chihiro").Hub[0]), "9")

    ' A related reason does not drop a real title match.
    related = { Hub: [{ type: "movie", Metadata: [md("1", "Batman Forever", "actor")] }] }
    eq(t, "title match kept whatever its reason", ids(PlexSearch_matching(related, "batman").Hub[0]), "1")

    eq(t, "punctuation-only query trusts the server", ids(PlexSearch_matching(batman, "!!").Hub[0]), "1,2,3,4,5")
    eq(t, "invalid container", PlexSearch_matching(invalid, "x").Hub.Count(), 0)
    eq(t, "hub without metadata", PlexSearch_matching({ Hub: [{ type: "movie" }] }, "x").Hub[0].Metadata.Count(), 0)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

function md(id as string, title as string, reason as dynamic) as object
    x = { ratingKey: id, type: "movie", title: title }
    if reason <> invalid then x.reason = reason
    return x
end function

function ids(hub as object) as string
    out = ""
    for each x in hub.Metadata
        if out <> "" then out = out + ","
        out = out + x.ratingKey
    end for
    return out
end function

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected '"; expected; "' got '"; actual; "'"
    end if
end sub
