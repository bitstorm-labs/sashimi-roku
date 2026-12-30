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
    testUpgradeAlone(t)
    testUpgradeFromBeforeSync(t)
    testUpgradeThenNewLogin(t)
    testEmptyChoice(t)
    testRows(t)
    testSignOutAndIn(t)
    testSignOutAndInUnsent(t)
    testPlexSignOutAndIn(t)
    testSixLoginsFit(t)
    testSignInNeverLost(t)
    testSettingThatDoesNotFit(t)
    testUpgradeInAFullRegistry(t)
    testFailedSignInWithRoom(t)
    testUpgradeThatDoesNotStick(t)
    testBackFromTheVersionBefore(t)
    testStartWritesNothing(t)
    testDefaultsTakeNoRoom(t)
    testReadCost(t)
    testPlex(t)
    testSyncOff(t)
    testKeyList(t)
    finish(t)
end sub

' ---------- The household ----------

function login(id as string) as object
    return { id: id, name: "https://" + id + ".test", url: "https://" + id + ".test", token: "tok-" + id, userId: "user-" + id, userName: id }
end function

function accountOf(h as object, who as string) as string
    return h.rig.call(h.settings, "AccountSettings_accountOfLogin", [login(who)])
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
    holds(h.rig, "bob", { resumeThresholdSeconds: entry("60", "300"), autoSkipIntro: entry("false", "1") })
    switchTo(h, "bob")
    sync(h)
    eq(t, "upgrade: bob keeps them, his stored one wins", shown(h, "autoSkipIntro") + shown(h, "resumeThresholdSeconds"), "true60")
    eq(t, "upgrade: nothing written", written(h, "ann") + written(h, "bob"), "")
    choose(h, "autoSkipCredits", "true")
    sync(h)
    eq(t, "upgrade: a change writes itself", written(h, "bob"), "autoSkipCredits=true,autoSkipIntro=false,resumeThresholdSeconds=60")
end sub

' Each device had seeded its own value at 1, and passed over the entry's ever
' since: the update must not turn anything on this Roku round.
sub testUpgradeAlone(t as object)
    old = oldInstall()
    old["homeRowOrder"] = FormatJson([{ id: "cw", kind: "cw", name: "Continue Watching", visible: false }, { id: "hero", kind: "hero", name: "Featured", visible: true }, { id: "lists", kind: "lists", name: "Lists", rail: false }])
    old["settingsSyncStamps"] = FormatJson({ autoSkipIntro: "1", preferredAudioLanguage: "1", resumeThresholdSeconds: "6000", homeRows: "1", sideMenu: "5000" })
    h = household(old, [login("ann")])
    rows = "[{""id"":""hero"",""on"":false},{""id"":""continueWatching"",""on"":true}]"
    menu = "[{""id"":""lists"",""menu"":true}]"
    holds(h.rig, "ann", { autoSkipIntro: entry("false", "1"), preferredAudioLanguage: entry("""de""", "1"), resumeThresholdSeconds: entry("60", "5000"), homeRows: entry(rows, "1"), sideMenu: entry(menu, "5000") })
    before = FormatJson(h.rig.call(h.settings, "AccountSettings_rows", [accountOf(h, "ann")]))
    sync(h)
    eq(t, "alone: the settings stay", shown(h, "autoSkipIntro") + shown(h, "preferredAudioLanguage") + shown(h, "resumeThresholdSeconds"), "truefi600")
    eq(t, "alone: the rows stay", FormatJson(h.rig.call(h.settings, "AccountSettings_rows", [accountOf(h, "ann")])), before)
    has(t, "alone: as they were", before, """visible"":false")
    eq(t, "alone: what was seen is no reason to write", written(h, "ann"), "")
    eq(t, "alone: the old copy is gone", h.rig.stored("settings", "homeRowOrder") + h.rig.stored("settings", "autoSkipIntro") + h.rig.stored("settings", "settingsSyncStamps"), "")

    holds(h.rig, "ann", { autoSkipIntro: entry("false", "9000"), homeRows: entry(rows, "9000") })
    sync(h)
    eq(t, "alone: a change made elsewhere since arrives", shown(h, "autoSkipIntro"), "default")
    hasNot(t, "alone: and its rows", Left(FormatJson(h.rig.call(h.settings, "AccountSettings_rows", [accountOf(h, "ann")])[1]), 200), """visible"":false")
    eq(t, "alone: still nothing written", written(h, "ann"), "")
end sub

sub testUpgradeFromBeforeSync(t as object)
    h = household({ autoSkipIntro: "true" }, [login("ann")])
    holds(h.rig, "ann", { autoSkipIntro: entry("false", "1"), autoSkipCredits: entry("true", "1") })
    sync(h)
    eq(t, "before sync: what was set stays, what wasn't is taken", shown(h, "autoSkipIntro") + shown(h, "autoSkipCredits"), "truetrue")
    eq(t, "before sync: nothing written", written(h, "ann"), "")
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
    h.rig.call(h.settings, "AccountSettings_saveRows", [accountOf(h, "ann"), ann])
    h.rig.call(h.settings, "SettingsSyncLocal_recordKeys", [["homeRows"]])
    switchTo(h, "bob")
    sync(h)
    eq(t, "rows: nothing of ann's to bob", written(h, "bob"), "")
    eq(t, "rows: bob has none of ann's", Instr(1, FormatJson(h.rig.call(h.settings, "AccountSettings_rows", [accountOf(h, "bob")])), """visible"":false"), 0)
    switchTo(h, "ann")
    sync(h)
    has(t, "rows: ann's sent when she is back", written(h, "ann"), "homeRows=[{""id"":""continueWatching"",""on"":false}")
end sub

' ---------- Logins that go, and come back ----------

function newEntry(entry as object) as object
    entry.id = entry.id + "2"
    return entry
end function

' Everybody signs out (Settings > Sign Out clears every login), then these
' sign in.
sub signOutThenIn(h as object, logins as object)
    h.rig.call(h.settings, "Registry_clearAllAuth", [])
    h.rig.call(h.scene, "onSignOut", [])
    h.rig.store("servers", "list", FormatJson(logins))
    switchTo(h, logins[0].id)
end sub

' With sync off nothing but this Roku has what ann chose.
sub testSignOutAndIn(t as object)
    h = household({ settingsSyncEnabled: "false" })
    choose(h, "autoSkipIntro", "true")
    ann = [{ id: "cw", kind: "cw", visible: false }, { id: "hero", kind: "hero", visible: true }]
    h.rig.call(h.settings, "AccountSettings_saveRows", [accountOf(h, "ann"), ann])
    signOutThenIn(h, [newEntry(login("bob"))])
    eq(t, "signed out: bob has none of ann's", shown(h, "autoSkipIntro"), "default")
    signOutThenIn(h, [newEntry(login("ann"))])
    eq(t, "signed out and in: still ann's", shown(h, "autoSkipIntro"), "true")
    eq(t, "signed out and in: her rows", FormatJson(h.rig.call(h.settings, "AccountSettings_rows", [accountOf(h, "ann")])[0].visible), "false")
end sub

sub testSignOutAndInUnsent(t as object)
    h = household()
    choose(h, "autoSkipIntro", "true")
    signOutThenIn(h, [newEntry(login("ann"))])
    sync(h)
    eq(t, "not sent before, sent now", written(h, "ann"), "autoSkipIntro=true")
end sub

sub testPlexSignOutAndIn(t as object)
    h = household({}, [plexLogin(), login("ann")])
    h.rig.on("GET", "plex.test", [{ code: 200, body: {} }])
    switchTo(h, "px")
    choose(h, "autoSkipIntro", "true")
    signOutThenIn(h, [newEntry(plexLogin())])
    eq(t, "plex: signed out and in, the same", shown(h, "autoSkipIntro"), "true")
    other = newEntry(plexLogin())
    other.userId = "user-py"
    signOutThenIn(h, [other])
    eq(t, "plex: another account of that server is not", shown(h, "autoSkipIntro"), "default")
end sub

' ---------- A full registry ----------

function hex(seed as integer) as string
    out = ""
    for i = 1 to 32
        seed = (seed * 73 + 41) mod 9973
        out = out + Mid("0123456789abcdef", (seed mod 16) + 1, 1)
    end for
    return out
end function

' Ids, tokens and addresses as long as real ones.
function bigLogin(n as integer) as object
    if n > 4
        uri = "https://192-168-1-20." + hex(n) + ".plex.direct:32400"
        connections = []
        for i = 1 to 3
            connections.push({ uri: uri + "/" + i.toStr(), local: i = 1, relay: i = 3 })
        end for
        token = Left(hex(n + 20), 20)
        return { id: "plex-entry-0000-4000-8000-00000000000" + n.toStr(), kind: "plex", name: "Living Room Server", url: "", uri: uri, token: token, accessToken: token, userId: "1234567" + n.toStr(), userName: "somebody", machineId: hex(n + 40) + "01234567", owned: true, ownerName: "", connections: connections }
    end if
    url = "https://jellyfin.somebody" + n.toStr() + ".example.com:8920"
    return { id: "jelly-entry-000-4000-8000-00000000000" + n.toStr(), name: url, url: url, token: hex(n), userId: hex(n + 20), userName: "somebody", isAdministrator: true }
end function

' Ten libraries, five lists and every built-in entry, as Home saves them.
function bigRows(h as object) as object
    libraries = []
    for i = 1 to 10
        libraries.push({ id: "library_" + hex(i), kind: "library", libraryId: hex(i), name: "Recently Added Library number " + i.toStr(), visible: i mod 2 = 0, rail: true })
    end for
    rows = h.rig.call(h.settings, "RailItems_defaults", [libraries])
    for i = 1 to 5
        rows.push({ id: "list_" + hex(i + 50), kind: "list", listId: hex(i + 50), name: "From somebody: A list with a name " + i.toStr(), visible: true })
    end for
    return rows
end function

' Everything a person can set, none of it at its default.
sub setEverything(h as object, account as string)
    values = { autoPlayNextEpisode: "false", autoSkipIntro: "true", autoSkipCredits: "true", resumeThresholdSeconds: "600", forceDirectPlay: "true", subtitlesDefaultOn: "true", preferredAudioLanguage: "ja", preferredSubtitleLanguage: "en", tvShuffleMode: "randomShowNextEpisode", defaultViewMode: "stretch", showQualityBadges: "false", showReviewRatings: "false", useEpisodeRatings: "true", use24HourTime: "true" }
    stamps = {}
    for each s in h.rig.call(h.settings, "SettingsSync_specs", [])
        if values.DoesExist(s.local) then h.rig.call(h.settings, "AccountSettings_write", [account, s.local, values[s.local]])
        stamps[s.key] = h.rig.call(h.settings, "SettingsSync_longOf", ["1762963200000"])
    end for
    h.rig.call(h.settings, "AccountSettings_saveRows", [account, bigRows(h)])
    h.rig.call(h.settings, "SettingsSyncLocal_saveStamps", [account, stamps])
end sub

function sixLogins() as object
    logins = []
    for i = 1 to 6
        logins.push(bigLogin(i))
    end for
    return logins
end function

sub testSixLoginsFit(t as object)
    logins = sixLogins()
    h = household({}, logins)
    signIns = h.rig.used()
    for each l in logins
        setEverything(h, h.rig.call(h.settings, "AccountSettings_accountOfLogin", [l]))
    end for
    print "six logins: "; signIns; " bytes without settings, "; h.rig.used(); " with all of them set"
    eq(t, "six logins with everything set fit 16 KB with room to spare", h.rig.used() < 14848, true)
    account = h.rig.call(h.settings, "AccountSettings_accountOfLogin", [logins[5]])
    eq(t, "and read back", h.rig.call(h.settings, "AccountSettings_read", [account, "tvShuffleMode"]), "randomShowNextEpisode")
    rows = h.rig.call(h.settings, "AccountSettings_rows", [account])
    eq(t, "the rows too", h.rig.call(h.settings, "SettingsSync_layoutChanges", [bigRows(h), rows]), [])
end sub

' The settings make room for a sign-in, a removed login's first.
sub testSignInNeverLost(t as object)
    logins = sixLogins()
    h = household({}, logins)
    accounts = []
    for each l in logins
        accounts.push(h.rig.call(h.settings, "AccountSettings_accountOfLogin", [l]))
        setEverything(h, accounts.Peek())
    end for
    logins.Pop()
    h.rig.store("servers", "list", FormatJson(logins))
    switchTo(h, logins[0].id)
    h.rig.room(h.rig.used())

    long = hex(90) + hex(91)
    h.rig.call(h.settings, "Registry_saveAuth", ["https://new.example.com", long, hex(92), "somebody new"])
    eq(t, "full: the token is kept", h.rig.stored("auth", "authToken"), long)
    eq(t, "full: a removed login's settings went", h.rig.call(h.settings, "AccountSettings_read", [accounts[5], "autoSkipIntro"]), "")
    eq(t, "full: a saved one's did not", h.rig.call(h.settings, "AccountSettings_read", [accounts[4], "autoSkipIntro"]), "true")

    h.rig.room(h.rig.used())
    eq(t, "full: and the login is saved", h.rig.call(h.settings, "Servers_addFromCurrentAuth", []), true)
    eq(t, "full: with the others", ParseJson(h.rig.stored("servers", "list")).Count(), 6)
    eq(t, "full: whoever is signed in keeps theirs", h.rig.call(h.settings, "AccountSettings_read", [accounts[0], "autoSkipIntro"]), "true")
end sub

' A setting that can't be kept is said, not stamped, and costs no sign-in.
sub testSettingThatDoesNotFit(t as object)
    h = household()
    h.rig.room(h.rig.used())
    servers = h.rig.stored("servers", "list")
    eq(t, "full: said so", h.rig.call(h.settings, "SettingsSyncLocal_choose", ["autoSkipIntro", "true"]), false)
    has(t, "full: in words", FormatJson(h.rig.global().toastMessage), "storage for apps is full")
    eq(t, "full: not stamped", h.rig.stored("accountSettings", "settingsSyncStamps|" + accountOf(h, "ann")), "")
    eq(t, "full: the logins are as they were", h.rig.stored("servers", "list"), servers)
    holds(h.rig, "ann", { autoSkipIntro: entry("true", "9000000000000") })
    sync(h)
    h.rig.room(100000)
    sync(h)
    eq(t, "full: taken from the server once there is room", shown(h, "autoSkipIntro"), "true")
end sub

sub testUpgradeInAFullRegistry(t as object)
    old = oldInstall()
    old["homeRowOrder"] = FormatJson(bigRows(household()))
    h = household({}, [login("ann"), login("bob")])
    for each k in old
        h.rig.store("settings", k, old[k])
    end for
    h.rig.call(h.settings, "Registry_deleteKey", ["settings", "settingsPerAccount"])
    h.rig.room(h.rig.used() + 100)
    switchTo(h, "bob")
    eq(t, "full upgrade: bob's", shown(h, "resumeThresholdSeconds"), "600")
    eq(t, "full upgrade: ann's", h.rig.call(h.settings, "AccountSettings_read", [accountOf(h, "ann"), "resumeThresholdSeconds"]), "600")
    eq(t, "full upgrade: the rows", h.rig.call(h.settings, "AccountSettings_rows", [accountOf(h, "ann")]).Count(), 23)
    eq(t, "full upgrade: the old copy is gone", h.rig.stored("settings", "homeRowOrder") + h.rig.stored("settings", "resumeThresholdSeconds"), "")
end sub

' A write can fail for another reason than room, and then nothing is dropped.
sub testFailedSignInWithRoom(t as object)
    h = household()
    choose(h, "autoSkipIntro", "true")
    h.rig.store("accountSettings", "autoSkipIntro|1", "true")
    h.rig.store("search", "recent", "[]")
    h.rig.refuse("auth")
    h.rig.call(h.settings, "Registry_saveAuth", ["https://new.example.com", hex(90), hex(92), "somebody new"])
    eq(t, "failed with room: a removed login keeps its settings", h.rig.stored("accountSettings", "autoSkipIntro|1"), "true")
    eq(t, "failed with room: ann too", shown(h, "autoSkipIntro"), "true")
    eq(t, "failed with room: and the searches", h.rig.stored("search", "recent"), "[]")
end sub

' The update can't be marked as done, so it runs again.
sub testUpgradeThatDoesNotStick(t as object)
    h = household()
    old = oldInstall()
    for each k in old
        h.rig.store("settings", k, old[k])
    end for
    h.rig.call(h.settings, "Registry_deleteKey", ["settings", "settingsPerAccount"])
    h.rig.call(h.settings, "Registry_deleteSection", ["accountSettings"])
    h.rig.refuse("settings")
    switchTo(h, "ann")
    eq(t, "not stuck: ann has the old values", shown(h, "resumeThresholdSeconds"), "600")
    choose(h, "resumeThresholdSeconds", "60")
    switchTo(h, "bob")
    switchTo(h, "ann")
    eq(t, "not stuck: her change stays", shown(h, "resumeThresholdSeconds"), "60")
    h.rig.refuse("")
    switchTo(h, "bob")
    switchTo(h, "ann")
    eq(t, "stuck later: her change stays", shown(h, "resumeThresholdSeconds"), "60")
    sync(h)
    eq(t, "stuck later: and is sent", written(h, "ann"), "resumeThresholdSeconds=60")
    eq(t, "stuck later: the old copy is gone", h.rig.stored("settings", "resumeThresholdSeconds") + h.rig.stored("settings", "settingsSyncStamps"), "")
end sub

' The version before writes its own copy again.
sub testBackFromTheVersionBefore(t as object)
    h = household()
    choose(h, "resumeThresholdSeconds", "60")
    old = oldInstall()
    old["homeRowOrder"] = "[]"
    for each k in old
        h.rig.store("settings", k, old[k])
    end for
    h.rig.store("settings", "maxBitrateMbps", "8")
    switchTo(h, "ann")
    left = ""
    for each k in old
        left = left + h.rig.stored("settings", k)
    end for
    eq(t, "updated again: its copy is gone", left, "")
    eq(t, "updated again: ann's is as it was", shown(h, "resumeThresholdSeconds"), "60")
    eq(t, "updated again: the Roku's own settings stay", h.rig.stored("settings", "maxBitrateMbps"), "8")
end sub

sub testStartWritesNothing(t as object)
    h = household()
    logins = [login("ann"), login("bob")]
    before = h.rig.flushes()
    h.rig.call(h.settings, "AccountSettings_enter", [accountOf(h, "ann"), logins])
    eq(t, "the same logins: no flush", h.rig.flushes() - before, 0)
    logins.Pop()
    h.rig.call(h.settings, "AccountSettings_enter", [accountOf(h, "ann"), logins])
    eq(t, "one fewer: kept", h.rig.stored("settings", "settingsLogins"), accountOf(h, "ann"))
end sub

' What a setting is already is not stored again.
sub testDefaultsTakeNoRoom(t as object)
    h = household()
    holds(h.rig, "ann", { autoSkipIntro: entry("false", "9000000000000"), resumeThresholdSeconds: entry("30", "9000000000000") })
    sync(h)
    eq(t, "a default is not stored", h.rig.stored("accountSettings", "autoSkipIntro|" + accountOf(h, "ann")) + h.rig.stored("accountSettings", "resumeThresholdSeconds|" + accountOf(h, "ann")), "")
    choose(h, "resumeThresholdSeconds", "600")
    choose(h, "resumeThresholdSeconds", "30")
    eq(t, "nor going back to it", h.rig.stored("accountSettings", "resumeThresholdSeconds|" + accountOf(h, "ann")), "")
    holds(h.rig, "ann", {})
    sync(h)
    eq(t, "it is sent all the same", written(h, "ann"), "autoSkipIntro=false,resumeThresholdSeconds=30")
end sub

' Every clock time drawn asks for one, set or not.
sub testReadCost(t as object)
    h = household()
    before = h.rig.reads()
    shown(h, "use24HourTime")
    eq(t, "a setting costs one registry read", h.rig.reads() - before, 1)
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
