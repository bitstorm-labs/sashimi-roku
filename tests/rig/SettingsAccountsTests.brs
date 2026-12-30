' Several people on one Roku: the real MainScene switching between their
' logins, settings changed the way the Settings screen does it, and the real
' SettingsSyncTask's requests. What one of them chooses is never shown, or
' written, as another's.

sub main()
    t = { passed: 0, failed: 0 }
    testNothingStored(t)
    testBackAgain(t)
    testOfflineChange(t)
    testSwitchInFlight(t)
    testUpgrade(t)
    testUpgradeThenNewLogin(t)
    testEmptyChoice(t)
    testRows(t)
    testRemovedLogin(t)
    testSignOutAndIn(t)
    testPlex(t)
    testSyncOff(t)
    testKeyList(t)
    finish(t)
end sub

' ---------- The household ----------

function login(id as string) as object
    return { id: id, name: "https://" + id + ".test", url: "https://" + id + ".test", token: "tok-" + id, userId: "user-" + id, userName: id }
end function

function plexLogin() as object
    return { id: "px", kind: "plex", name: "Plex", url: "", uri: "https://plex.test", token: "tok-px", accessToken: "tok-px", userId: "user-px", userName: "px", machineId: "mach", connections: [] }
end function

' Ann signed in, Bob's login saved too. before: "settings" registry values
' from the version before.
function household(before = {} as object, logins = invalid as dynamic) as object
    rig = newRig()
    if logins = invalid then logins = [login("ann"), login("bob")]
    rig.store("servers", "list", FormatJson(logins))
    rig.store("servers", "activeId", logins[0].id)
    rig.store("auth", "serverUrl", logins[0].url)
    rig.store("auth", "authToken", logins[0].token)
    rig.store("auth", "userId", logins[0].userId)
    for each k in before
        rig.store("settings", k, before[k])
    end for
    rig.on("GET", "", [{ code: 404 }])
    rig.on("POST", "", [{ code: 404 }])
    rig.on("POST", "/DisplayPreferences/", [{ code: 204 }])
    holds(rig, "ann", {})
    holds(rig, "bob", {})
    scene = CreateObject("roSGNode", "MainScene")
    rig.run()
    return { rig: rig, scene: scene, settings: CreateObject("roSGNode", "SettingsScreen"), sync: CreateObject("roSGNode", "SettingsSyncTask") }
end function

' What that person's account has stored.
sub holds(rig as object, who as string, custom as object, meanwhile = invalid as dynamic)
    answer = { body: { "Id": "sashimi-settings", "CustomPrefs": custom } }
    if meanwhile <> invalid then answer.meanwhile = meanwhile
    rig.on("GET", who + ".test/DisplayPreferences/", [answer])
end sub

function entry(json as string, stamp as string) as string
    return "{""v"":" + json + ",""t"":" + stamp + "}"
end function

sub switchTo(h as object, id as string)
    ' onSwitchServer's last lines: it clears the field that called it, and
    ' brs loses the id over that.
    h.rig.call(h.scene, "Servers_activate", [id])
    h.rig.call(h.scene, "clearAllScreens", [])
    h.rig.call(h.scene, "openActiveSession", [false])
    h.rig.run()
end sub

sub choose(h as object, key as string, value as string)
    h.rig.call(h.settings, "AppSettings_write", [key, value])
    h.rig.call(h.settings, "SettingsSyncLocal_recordChange", [key])
end sub

function shown(h as object, key as string) as string
    return h.rig.call(h.settings, "AppSettings_read", [key, "default"])
end function

sub sync(h as object)
    h.rig.call(h.sync, "reconcile", [])
end sub

' The settings written to that person's account so far, a write per line.
function written(h as object, who as string) as string
    out = []
    for each r in h.rig.sent(who + ".test/DisplayPreferences/")
        if r.method = "POST"
            custom = ParseJson(r.body)["CustomPrefs"]
            custom.Delete("schema")
            keys = custom.Keys()
            keys.Sort()
            line = []
            for each k in keys
                line.push(k + "=" + FormatJson(ParseJson(custom[k]).v))
            end for
            out.push(line.Join(","))
        end if
    end for
    return out.Join("/")
end function

' ---------- Switching ----------

sub testNothingStored(t as object)
    h = household()
    choose(h, "autoSkipIntro", "true")
    choose(h, "showQualityBadges", "false")
    h.rig.global().showQualityBadges = false
    h.rig.global().sessionViewMode = "zoom"
    sync(h)
    eq(t, "ann's go to ann", written(h, "ann"), "autoSkipIntro=true,showQualityBadges=false")
    switchTo(h, "bob")
    sync(h)
    eq(t, "nothing of ann's to bob", written(h, "bob"), "")
    eq(t, "bob sees the default", shown(h, "autoSkipIntro"), "default")
    eq(t, "and so do the screens", h.rig.global().showQualityBadges, true)
    eq(t, "without ann's view mode", h.rig.global().sessionViewMode, "")
end sub

sub testBackAgain(t as object)
    h = household()
    choose(h, "resumeThresholdSeconds", "600")
    sync(h)
    holds(h.rig, "bob", { resumeThresholdSeconds: entry("60", "9000000000000") })
    switchTo(h, "bob")
    sync(h)
    eq(t, "bob's own", shown(h, "resumeThresholdSeconds"), "60")
    switchTo(h, "ann")
    eq(t, "ann's again", shown(h, "resumeThresholdSeconds"), "600")
    eq(t, "bob's stay bob's", written(h, "bob"), "")
end sub

sub testOfflineChange(t as object)
    h = household()
    h.rig.on("GET", "ann.test/DisplayPreferences/", [{ code: -6 }])
    choose(h, "autoSkipIntro", "true")
    sync(h)
    holds(h.rig, "bob", { autoSkipIntro: entry("false", "9000000000000") })
    switchTo(h, "bob")
    sync(h)
    holds(h.rig, "ann", {})
    switchTo(h, "ann")
    sync(h)
    eq(t, "sent once ann is back", written(h, "ann"), "autoSkipIntro=true")
    eq(t, "and never to bob", written(h, "bob"), "")
end sub

' Ann's answer comes when bob is signed in.
sub testSwitchInFlight(t as object)
    h = household()
    choose(h, "autoSkipCredits", "true")
    holds(h.rig, "ann", { autoSkipIntro: entry("true", "9000000000000") }, { serverUrl: "https://bob.test", authToken: "tok-bob", userId: "user-bob" })
    sync(h)
    switchTo(h, "bob")
    sync(h)
    eq(t, "in flight: not applied to bob", shown(h, "autoSkipIntro"), "default")
    eq(t, "in flight: nothing written", written(h, "ann") + written(h, "bob"), "")
end sub

' ---------- Upgrading ----------

function oldInstall() as object
    return { autoSkipIntro: "true", preferredAudioLanguage: "fi", resumeThresholdSeconds: "600", settingsSyncSeeded: " 2", settingsSyncStamps: FormatJson({ autoSkipIntro: "5000", resumeThresholdSeconds: "6000" }) }
end function

sub testUpgrade(t as object)
    h = household(oldInstall())
    sync(h)
    eq(t, "upgrade: ann keeps them", shown(h, "autoSkipIntro") + shown(h, "resumeThresholdSeconds"), "true600")
    holds(h.rig, "bob", { resumeThresholdSeconds: entry("60", "1") })
    switchTo(h, "bob")
    sync(h)
    eq(t, "upgrade: bob keeps them, his stored one wins", shown(h, "autoSkipIntro") + shown(h, "resumeThresholdSeconds"), "true60")
    eq(t, "upgrade: nothing written", written(h, "ann") + written(h, "bob"), "")
    choose(h, "autoSkipCredits", "true")
    sync(h)
    eq(t, "upgrade: a change writes itself", Instr(1, written(h, "bob"), "autoSkipCredits=true") > 0 and Instr(1, written(h, "bob"), "autoSkipIntro") = 0, true)
end sub

sub testUpgradeThenNewLogin(t as object)
    h = household(oldInstall(), [login("ann")])
    h.rig.store("servers", "list", FormatJson([login("ann"), login("bob")]))
    switchTo(h, "bob")
    sync(h)
    eq(t, "added later: the defaults", shown(h, "autoSkipIntro"), "default")
    eq(t, "added later: nothing written", written(h, "bob"), "")
end sub

' Back to "Default" is a choice, not "never chose".
sub testEmptyChoice(t as object)
    h = household(oldInstall())
    choose(h, "preferredAudioLanguage", "")
    eq(t, "language back on default", shown(h, "preferredAudioLanguage"), "default")
    sync(h)
    eq(t, "and that is what's sent", written(h, "ann"), "preferredAudioLanguage=""""")
end sub

' ---------- Home & Side Menu ----------

sub testRows(t as object)
    h = household()
    ann = [{ id: "cw", kind: "cw", visible: false }, { id: "hero", kind: "hero", visible: true }]
    h.rig.call(h.settings, "AccountSettings_saveRows", ["user-ann@https://ann.test", ann])
    h.rig.call(h.settings, "SettingsSyncLocal_recordKeys", [["homeRows"]])
    switchTo(h, "bob")
    sync(h)
    eq(t, "rows: nothing of ann's to bob", written(h, "bob"), "")
    eq(t, "rows: bob has none of ann's", Instr(1, FormatJson(h.rig.call(h.settings, "AccountSettings_rows", ["user-bob@https://bob.test"])), """visible"":false"), 0)
    switchTo(h, "ann")
    sync(h)
    has(t, "rows: ann's sent when she is back", written(h, "ann"), "homeRows=[{""id"":""continueWatching"",""on"":false}")
end sub

' ---------- Logins that go ----------

sub testRemovedLogin(t as object)
    h = household()
    switchTo(h, "bob")
    choose(h, "autoSkipIntro", "true")
    h.rig.store("servers", "list", FormatJson([login("ann")]))
    switchTo(h, "ann")
    eq(t, "a removed login's settings go", h.rig.stored("accountSettings", "autoSkipIntro|user-bob@https://bob.test"), "")
end sub

sub testSignOutAndIn(t as object)
    h = household()
    choose(h, "autoSkipIntro", "true")
    ' Signed out, then the same person again: a new entry in the list.
    again = login("ann")
    again.id = "new"
    h.rig.store("servers", "list", FormatJson([again]))
    switchTo(h, "new")
    eq(t, "still ann's", shown(h, "autoSkipIntro"), "true")
    sync(h)
    eq(t, "and sent", written(h, "ann"), "autoSkipIntro=true")
end sub

sub testPlex(t as object)
    h = household({}, [login("ann"), plexLogin()])
    h.rig.on("GET", "plex.test", [{ code: 200, body: {} }])
    choose(h, "autoSkipIntro", "true")
    switchTo(h, "px")
    eq(t, "plex: its own", shown(h, "autoSkipIntro"), "default")
    choose(h, "autoSkipCredits", "true")
    sync(h)
    eq(t, "plex: no sync request", h.rig.sent("/DisplayPreferences/sashimi-settings").Count(), 0)
    switchTo(h, "ann")
    sync(h)
    eq(t, "plex: its change isn't ann's", written(h, "ann"), "autoSkipIntro=true")
end sub

sub testSyncOff(t as object)
    h = household({ settingsSyncEnabled: "false" })
    choose(h, "autoSkipIntro", "true")
    sync(h)
    switchTo(h, "bob")
    sync(h)
    eq(t, "off: no request", h.rig.sent("/DisplayPreferences/sashimi-settings").Count(), 0)
    eq(t, "off: still each their own", shown(h, "autoSkipIntro"), "default")
end sub

' The quick list of keys is SettingsSync's.
sub testKeyList(t as object)
    h = household()
    for each s in h.rig.call(h.settings, "SettingsSync_specs", [])
        eq(t, s.local + " is per account", h.rig.call(h.settings, "AccountSettings_isPerAccount", [s.local]), true)
    end for
    eq(t, "the sync switch is the device's", h.rig.call(h.settings, "AccountSettings_isPerAccount", ["settingsSyncEnabled"]), false)
    eq(t, "the bitrate cap is the device's", h.rig.call(h.settings, "AccountSettings_isPerAccount", ["maxBitrateMbps"]), false)
end sub
