' Off-device tests for source/utils/Licenses.bs (Settings > Licenses): what
' the page lists, that every listed licence text is in the staged package
' (tests/run.js resolves pkg: inside out/), and the paragraph blocks the text
' is shown in. Same split vectors as Apple's SashimiTests/LicensesTests.swift.

sub main()
    t = { passed: 0, failed: 0 }

    testBundledComponents(t)
    testEveryLicenceIsPackaged(t)
    testParagraphSplit(t)
    testLongParagraph(t)
    testNotice(t)
    testTmdbAttribution(t)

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

function lineCount(s as string) as integer
    n = 1
    for i = 1 to Len(s)
        if Mid(s, i, 1) = Chr(10) then n++
    end for
    return n
end function

sub testBundledComponents(t as object)
    names = {}
    for each c in Licenses_bundled()
        eq(t, c.name + " listed once", names.DoesExist(c.name), false)
        names[c.name] = c.licence
    end for
    ' The typeface in fonts/ and the runtime bsc writes into every build.
    eq(t, "Inter is OFL", names["Inter"], "OFL-1.1")
    eq(t, "bslib is MIT", names["bslib"], "MIT")
end sub

sub testEveryLicenceIsPackaged(t as object)
    for each c in Licenses_bundled()
        text = ReadAsciiFile(c.resource)
        eq(t, c.name + " text is packaged", Len(text) > 0, true)
        blocks = Licenses_paragraphs(text)
        eq(t, c.name + " splits into paragraphs", blocks.count() > 1, true)
        longest = 0
        for each b in blocks
            if lineCount(b) > longest then longest = lineCount(b)
        end for
        eq(t, c.name + " blocks fit the screen", longest <= 20, true)
    end for
    inter = ReadAsciiFile("pkg:/licenses/Inter.txt")
    eq(t, "Inter's copyright notice", Instr(1, inter, "Copyright (c) 2016 The Inter Project Authors") > 0, true)
    eq(t, "Inter's licence is the OFL", Instr(1, inter, "SIL OPEN FONT LICENSE Version 1.1") > 0, true)
    for each word in ["Copyright", "Font Software", "Reserved Font Name"]
        eq(t, "Inter's licence has " + word, Instr(1, inter, word) > 0, true)
    end for
    ' A whitespace-stripping pass once ate line-final "t"s.
    eq(t, "no truncated Copyright", Instr(1, inter, "Copyrigh" + Chr(10)), 0)
    eq(t, "no truncated Font", Instr(1, inter, "Fon" + Chr(10)), 0)
        eq(t, "bslib's copyright notice", Instr(1, ReadAsciiFile("pkg:/licenses/bslib.txt"), "Copyright (c) 2021 RokuCommunity") > 0, true)
end sub

sub testParagraphSplit(t as object)
    lf = Chr(10)
    crlf = Chr(13) + Chr(10)
    text = "  GNU LESSER GENERAL PUBLIC LICENSE" + lf + "  Version 2.1" + lf + lf + " " + Chr(9) + " " + lf + lf + "0. This applies" + lf + "to any library." + crlf + crlf + "END" + lf + lf
    p = Licenses_paragraphs(text)
    eq(t, "paragraph count", p.count(), 3)
    if p.count() = 3
        eq(t, "first keeps its inner break", p[0], "GNU LESSER GENERAL PUBLIC LICENSE" + lf + "  Version 2.1")
        eq(t, "CRLF normalised", p[1], "0. This applies" + lf + "to any library.")
        eq(t, "last", p[2], "END")
    end if
    eq(t, "empty text", Licenses_paragraphs("").count(), 0)
    eq(t, "not text", Licenses_paragraphs(invalid).count(), 0)
end sub

sub testLongParagraph(t as object)
    lines = []
    for i = 1 to 45
        lines.push("line " + i.ToStr())
    end for
    blocks = Licenses_paragraphs(lines.Join(Chr(10)))
    sizes = []
    for each b in blocks
        sizes.push(lineCount(b).ToStr())
    end for
    eq(t, "cut into 20-line blocks", sizes.Join(","), "20,20,5")
    eq(t, "nothing lost", blocks.Join(Chr(10)), lines.Join(Chr(10)))
end sub

sub testNotice(t as object)
    eq(t, "notice names the source repo", Instr(1, Licenses_notice(), "https://github.com/bitstorm-labs/sashimi-roku") > 0, true)
end sub

' The TMDB logo is drawn beside ratings (GridItem, HomeItem, HeroBanner,
' UpNextOverlay); TMDB's terms require this exact notice wherever it is.
sub testTmdbAttribution(t as object)
    eq(t, "TMDB notice wording", Licenses_attribution(), "This product uses the TMDB API but is not endorsed or certified by TMDB.")
end sub
