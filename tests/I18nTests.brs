' Off-device tests for source/utils/I18n.bs, run by tests/run.js once per
' device locale with the staged locale/ folder as pkg:/, so tr() reads the
' shipped translations.ts the way a Roku does: a file it can't parse, or a
' date template that loses a value, fails here.

sub main()
    t = { passed: 0, failed: 0 }
    loc = CreateObject("roDeviceInfo").GetCurrentLocale()

    testFmt(t)
    testDates(t, loc)

    print "["; loc; "] passed: "; t.passed; " failed: "; t.failed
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

sub testFmt(t as object)
    eq(t, "one value", I18n_fmt("Season %1", [3]), "Season 3")
    eq(t, "values move", I18n_fmt("%2 of %1", ["A", "B"]), "B of A")
    eq(t, "%10 is not %1 then 0", I18n_fmt("%1 %10", ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j"]), "a j")
    eq(t, "a value is used as given", I18n_fmt("%1", ["50%"]), "50%")
    eq(t, "an unused placeholder stays", I18n_fmt("%1 %2", ["a"]), "a %2")
    eq(t, "a float", I18n_fmt("%1", [1.5]), "1.5")
    eq(t, "a value is never filled in again", I18n_fmt("%1 results for %2", [3, "%1"]), "3 results for %1")
    eq(t, "a later value is never filled in again", I18n_fmt("%2 then %1", ["x", "%1"]), "%1 then x")
    eq(t, "a bare percent stays", I18n_fmt("100% of %1", ["it"]), "100% of it")
    eq(t, "%0 stays", I18n_fmt("%0 %1", ["a"]), "%0 a")
end sub

sub testDates(t as object, loc as string)
    want = {
        en_US: { long: "June 15, 2012", short: "Sep 3, 2024", dm: "Dec 25", mon: "Mon", tue: "Tuesday", may: "May" }
        de_DE: { long: "15. Juni 2012", short: "3. Sept. 2024", dm: "25. Dez.", mon: "Mo.", tue: "Dienstag", may: "Mai" }
        es_ES: { long: "15 de junio de 2012", short: "3 de sept de 2024", dm: "25 dic", mon: "lun", tue: "martes", may: "mayo" }
        fr_CA: { long: "15 juin 2012", short: "3 sept. 2024", dm: "25 déc.", mon: "lun.", tue: "mardi", may: "mai" }
        pt_BR: { long: "15 de junho de 2012", short: "3 de set de 2024", dm: "25 de dez", mon: "seg", tue: "terça-feira", may: "maio" }
    }[loc]
    if want = invalid
        eq(t, "a locale this suite knows", loc, "en_US")
        return
    end if
    eq(t, "long date", I18n_longDate(2012, 6, 15), want.long)
    eq(t, "short date", I18n_shortDate(2024, 9, 3), want.short)
    eq(t, "day and month", I18n_dayMonth(12, 25), want.dm)
    eq(t, "weekday", I18n_weekdayShort(1), want.mon)
    eq(t, "weekday name", I18n_weekdayName(2), want.tue)
    eq(t, "weekday name 7", I18n_weekdayName(7), "")
    eq(t, "short May is the long one", I18n_monthShort(5), want.may)
    eq(t, "month 0", I18n_monthName(0), "")
    eq(t, "month 13", I18n_monthShort(13), "")
    eq(t, "weekday 7", I18n_weekdayShort(7), "")
    eq(t, "no date without a month", I18n_longDate(2012, 0, 15), "")
end sub
