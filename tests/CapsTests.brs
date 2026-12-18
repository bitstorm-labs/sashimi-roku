' Off-device tests for source/utils/Caps.bs, Theme.bs and ServerKind.bs, run
' by tests/run.js against the transpiled modules: which features a server kind
' offers, its accent colours, and the pure saved-server helpers.

sub main()
    t = { passed: 0, failed: 0 }

    testCapsJellyfin(t)
    testCapsPlex(t)
    testThemeColours(t)
    testKindOf(t)
    testDuplicatePlex(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    same = false
    if type(actual) = type(expected)
        same = (actual = expected)
    end if
    if same
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

function capKeys() as object
    return ["channels", "wrapped", "lists", "watchlist", "favorites", "adminDashboard", "quickConnect", "serverPlugins", "settingsSync", "remoteControl", "trickplay", "adaptiveQuality", "requests"]
end function

sub testCapsJellyfin(t as object)
    for each kind in ["jellyfin", "", "something-else"]
        caps = Caps_forKind(kind)
        for each k in capKeys()
            eq(t, "jellyfin " + kind + " " + k, caps[k], true)
        end for
    end for
    eq(t, "no extra keys", Caps_forKind("jellyfin").count(), capKeys().count())
end sub

sub testCapsPlex(t as object)
    caps = Caps_forKind("plex")
    for each k in capKeys()
        eq(t, "plex " + k, caps[k], (k = "requests"))
    end for
    eq(t, "isPlex plex", Caps_isPlex("plex"), true)
    eq(t, "isPlex jellyfin", Caps_isPlex("jellyfin"), false)
    eq(t, "isPlex empty", Caps_isPlex(""), false)
end sub

sub testThemeColours(t as object)
    eq(t, "accent jf", Theme_accent("jellyfin"), "#8C5CC7FF")
    eq(t, "accent plex", Theme_accent("plex"), "#E5A00DFF")
    eq(t, "bright jf", Theme_accentBright("jellyfin"), "#BD3EEDFF")
    eq(t, "bright plex", Theme_accentBright("plex"), "#E5A00DFF")
    eq(t, "on jf", Theme_onAccent("jellyfin"), "#FFFFFFFF")
    eq(t, "on plex", Theme_onAccent("plex"), "#111111FF")
    eq(t, "suffix jf", Theme_assetSuffix("jellyfin"), "")
    eq(t, "suffix plex", Theme_assetSuffix("plex"), "_plex")
    eq(t, "accent unknown", Theme_accent(""), "#8C5CC7FF")
end sub

sub testKindOf(t as object)
    eq(t, "empty entry", ServerKind_kindOf({}), "jellyfin")
    eq(t, "empty kind", ServerKind_kindOf({ kind: "" }), "jellyfin")
    eq(t, "plex", ServerKind_kindOf({ kind: "plex" }), "plex")
    eq(t, "invalid", ServerKind_kindOf(invalid), "jellyfin")
end sub

sub testDuplicatePlex(t as object)
    list = [
        { id: "a", url: "http://x", userId: "1" }
        { id: "b", kind: "plex", machineId: "aaaa", userId: "42" }
    ]
    eq(t, "same machine+account", ServerKind_isDuplicatePlex(list, "aaaa", "42"), true)
    eq(t, "other account", ServerKind_isDuplicatePlex(list, "aaaa", "43"), false)
    eq(t, "other machine", ServerKind_isDuplicatePlex(list, "bbbb", "42"), false)
    eq(t, "jellyfin entry never matches", ServerKind_isDuplicatePlex([{ id: "a", machineId: "aaaa", userId: "42" }], "aaaa", "42"), false)
end sub
