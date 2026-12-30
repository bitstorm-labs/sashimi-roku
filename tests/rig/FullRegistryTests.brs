' A Roku whose storage for apps is nearly full, as measured on one (roku.js):
' what can't be stored changes nothing, on screen, at the server or in what the
' next start finds, and doesn't keep the next thing from being stored.

sub main()
    t = { passed: 0, failed: 0 }
    testSettingRefused(t)
    testValueWithoutItsStamp(t)
    testLastBytes(t)
    testRowsRefused(t)
    testPlayerPicksRefused(t)
    testUpgradeNoRoom(t)
    testUpgradeResumes(t)
    testSavedLoginKeepsItsSettings(t)
    testSwitchAtEverySize(t)
    testSwitchRefused(t)
    testSignInRefused(t)
    testNothingDroppedInVain(t)
    testRemoveRefused(t)
    testRequestsSignInRefused(t)
    testAnotherThread(t)
    testSecondFlushRefused(t)
    testRemoveRevokes(t)
    testSignOutRevokes(t)
    testPlexSignOutRefused(t)
    finish(t)
end sub

function login(id as string, token = "" as string) as object
    if token = "" then token = "tok-" + id
    return { id: id, name: "https://" + id + ".test", url: "https://" + id + ".test", token: token, userId: "user-" + id, userName: id }
end function

' The first login signed in. before: "settings" registry values.
function household(logins as object, before = {} as object) as object
    rig = newRig()
    rig.store("servers", "list", FormatJson(logins))
    rig.store("servers", "activeId", logins[0].id)
    rig.store("auth", "serverUrl", logins[0].url)
    rig.store("auth", "authToken", logins[0].token)
    rig.store("auth", "serverKind", "jellyfin")
    rig.store("auth", "userId", logins[0].userId)
    rig.store("auth", "userName", logins[0].userName)
    for each k in before
        rig.store("settings", k, before[k])
    end for
    rig.on("GET", "", [{ code: 404 }])
    rig.on("POST", "", [{ code: 404 }])
    rig.on("GET", "/DisplayPreferences/", [{ body: { "Id": "sashimi-settings", "CustomPrefs": {} } }])
    rig.on("POST", "/DisplayPreferences/", [{ code: 204 }])
    return open(rig)
end function

function open(rig as object) as object
    scene = CreateObject("roSGNode", "MainScene")
    rig.run()
    return { rig: rig, scene: scene, settings: CreateObject("roSGNode", "SettingsScreen"), sync: CreateObject("roSGNode", "SettingsSyncTask") }
end function

function relaunch(h as object) as object
    h.rig.restart()
    return open(h.rig)
end function

function choose(h as object, key as string, value as string) as boolean
    return h.rig.call(h.settings, "SettingsSyncLocal_choose", [key, value])
end function

function shown(h as object, key as string) as string
    return h.rig.call(h.settings, "AppSettings_read", [key, "default"])
end function

function accountOf(h as object, l as object) as string
    return h.rig.call(h.settings, "AccountSettings_accountOfLogin", [l])
end function

' The posts to the settings entry once this Roku has synced.
function posted(h as object) as integer
    h.rig.forget()
    h.rig.call(h.sync, "reconcile", [])
    n = 0
    for each r in h.rig.sent("/DisplayPreferences/")
        if r.method = "POST" then n = n + 1
    end for
    return n
end function

' Whether something small can still be stored.
function canStore(h as object) as boolean
    h.rig.call(h.settings, "Registry_write", ["settings", "x", "1"])
    return h.rig.stored("settings", "x") = "1"
end function

function long(n as integer) as string
    out = ""
    for i = 1 to n
        out = out + Mid("0123456789abcdef", (i * 7 mod 16) + 1, 1)
    end for
    return out
end function

' ---------- A setting ----------

sub testSettingRefused(t as object)
    h = household([login("ann")])
    choose(h, "resumeThresholdSeconds", "600")
    posted(h)
    h.rig.room(h.rig.used() + 40)
    pings = h.rig.global().settingsSyncPing
    eq(t, "refused: said so", choose(h, "tvShuffleMode", "randomShowNextEpisode"), false)
    eq(t, "refused: not shown", shown(h, "tvShuffleMode"), "default")
    eq(t, "refused: the server isn't asked", h.rig.global().settingsSyncPing, pings)
    h.rig.on("GET", "/DisplayPreferences/", [{ body: { "CustomPrefs": { resumeThresholdSeconds: "{""v"":600,""t"":9000000000000}" } } }])
    eq(t, "refused: nor written to", posted(h), 0)
    eq(t, "refused: the next small thing is stored", canStore(h), true)
    h = relaunch(h)
    eq(t, "refused: what was set before is there after a restart", shown(h, "resumeThresholdSeconds"), "600")
end sub

' Room for the value and not for when it was chosen: neither is kept.
sub testValueWithoutItsStamp(t as object)
    h = household([login("ann")])
    account = accountOf(h, login("ann"))
    h.rig.room(h.rig.used() + Len("accountSettings" + "autoSkipIntro|" + account + "true") + 4 + 20)
    eq(t, "no stamp: said so", choose(h, "autoSkipIntro", "true"), false)
    eq(t, "no stamp: not shown", shown(h, "autoSkipIntro"), "default")
    eq(t, "no stamp: not stored", h.rig.stored("accountSettings", "autoSkipIntro|" + account), "")
    eq(t, "no stamp: the next small thing is stored", canStore(h), true)
end sub

' Flush answers true with 0 to 3 bytes left and has stored nothing.
sub testLastBytes(t as object)
    for each forgets in [false, true]
        for left = 0 to 3
            name = "last bytes, " + left.toStr() + ": "
            h = household([login("ann")])
            h.rig.store("settings", "note", "old")
            h.rig.forgets(forgets)
            h.rig.room(h.rig.used() + 100 + left)
            eq(t, name + "said so", h.rig.call(h.settings, "Registry_write", ["settings", "note", long(103)]), false)
            eq(t, name + "the old value is read", h.rig.call(h.settings, "Registry_read", ["settings", "note"]), "old")
            eq(t, name + "and stored", h.rig.stored("settings", "note"), "old")
        end for
    end for
end sub

' The Home & Side Menu editor, closed with a row turned off.
sub testRowsRefused(t as object)
    h = household([login("ann")])
    account = accountOf(h, login("ann"))
    rows = h.rig.call(h.settings, "RailItems_defaults", [[{ id: "library_1", kind: "library", libraryId: "1", name: "Films", visible: true, rail: true }]])
    h.rig.call(h.settings, "AccountSettings_saveRows", [account, rows])
    before = h.rig.stored("accountSettings", "homeRowOrder|" + account)
    h.rig.room(h.rig.used() + 30)
    pings = h.rig.global().settingsSyncPing
    h.rig.call(h.settings, "openHomeRowsEditor", [])
    h.rig.call(h.settings, "handleHomeRowsKey", ["right"])
    h.rig.call(h.settings, "handleHomeRowsKey", ["back"])
    has(t, "rows: said so", FormatJson(h.rig.global().toastMessage), "storage for apps is full")
    eq(t, "rows: as they were", h.rig.call(h.settings, "Registry_read", ["accountSettings", "homeRowOrder|" + account]), before)
    eq(t, "rows: the server isn't asked", h.rig.global().settingsSyncPing, pings)
    h.rig.room(100000)
    h.rig.call(h.settings, "openHomeRowsEditor", [])
    h.rig.call(h.settings, "handleHomeRowsKey", ["right"])
    h.rig.call(h.settings, "handleHomeRowsKey", ["back"])
    eq(t, "rows: kept with room", h.rig.stored("accountSettings", "homeRowOrder|" + account) <> before, true)
    eq(t, "rows: and sent", h.rig.global().settingsSyncPing > pings, true)
end sub

' The player's remembered tracks went around Registry.
sub testPlayerPicksRefused(t as object)
    h = household([login("ann")])
    player = CreateObject("roSGNode", "PlayerScreen")
    h.rig.room(h.rig.used() + 60)
    h.rig.call(player, "TrackMemory_save", [{ item: { note: long(200) } }])
    eq(t, "tracks: the next small thing is stored", canStore(h), true)
end sub

' ---------- The update to settings per account ----------

function oldSettings() as object
    return { autoPlayNextEpisode: "false", autoSkipIntro: "true", autoSkipCredits: "true", resumeThresholdSeconds: "600", forceDirectPlay: "true", subtitlesDefaultOn: "true", preferredAudioLanguage: "ja", preferredSubtitleLanguage: "en", tvShuffleMode: "randomShowNextEpisode", defaultViewMode: "stretch", showQualityBadges: "false", showReviewRatings: "false", useEpisodeRatings: "true", use24HourTime: "true" }
end function

function sixLogins() as object
    out = []
    for each id in ["ann", "bob", "cat", "dan", "eve", "fay"]
        out.push(login(id))
    end for
    return out
end function

' Six logins, the values from before and `free` bytes, not updated yet.
function notUpdated(free as integer) as object
    h = household(sixLogins())
    h.rig.call(h.settings, "Registry_deleteSection", ["settings"])
    h.rig.call(h.settings, "Registry_deleteSection", ["accountSettings"])
    old = oldSettings()
    for each k in old
        h.rig.store("settings", k, old[k])
    end for
    h.rig.room(h.rig.used() + free)
    return h
end function

sub everybodyHasTheirs(t as object, name as string, h as object)
    old = oldSettings()
    missing = []
    for each l in sixLogins()
        for each k in old
            if h.rig.stored("accountSettings", k + "|" + accountOf(h, l)) <> old[k] then missing.push(l.id + " " + k)
        end for
    end for
    eq(t, name + "everybody has the old values", missing, [])
    eq(t, name + "the old copy is gone", h.rig.stored("settings", "tvShuffleMode"), "")
end sub

sub testUpgradeNoRoom(t as object)
    h = notUpdated(62)
    for start = 1 to 2
        name = "update, start " + start.toStr() + ": "
        before = h.rig.flushes()
        h = relaunch(h)
        n = h.rig.flushes() - before
        print "update without room: "; n; " flushes"
        eq(t, name + "a handful of flushes", n < 12, true)
        old = oldSettings()
        lost = []
        for each k in old
            if h.rig.stored("settings", k) <> old[k] then lost.push(k)
        end for
        eq(t, name + "nothing is lost", lost, [])
    end for
    eq(t, "update: the next small thing is stored", canStore(h), true)
    h.rig.room(100000)
    h = relaunch(h)
    everybodyHasTheirs(t, "update, room later: ", h)
end sub

' Some of them get theirs, one of those changes something, and then there is
' room for the rest.
sub testUpgradeResumes(t as object)
    h = notUpdated(1500)
    h = relaunch(h)
    ann = accountOf(h, login("ann"))
    fay = accountOf(h, login("fay"))
    eq(t, "part: ann has hers", shown(h, "tvShuffleMode"), "randomShowNextEpisode")
    eq(t, "part: fay has not", h.rig.stored("accountSettings", "tvShuffleMode|" + fay), "")
    eq(t, "part: so the old copy stays", h.rig.stored("settings", "tvShuffleMode"), "randomShowNextEpisode")
    h.rig.room(100000)
    choose(h, "tvShuffleMode", "randomEpisode")
    ' Fay changes one thing before she is given the others.
    h.rig.call(h.settings, "Servers_activate", ["fay"])
    h.rig.global().settingsAccount = fay
    choose(h, "resumeThresholdSeconds", "60")
    h = relaunch(h)
    eq(t, "part: fay's own change stays", h.rig.stored("accountSettings", "resumeThresholdSeconds|" + fay), "60")
    eq(t, "part: she gets the rest", h.rig.stored("accountSettings", "tvShuffleMode|" + fay), "randomShowNextEpisode")
    eq(t, "part: ann's change stays", h.rig.stored("accountSettings", "tvShuffleMode|" + ann), "")
    eq(t, "part: the old copy is gone", h.rig.stored("settings", "tvShuffleMode"), "")
end sub

' The list of saved logins didn't fit, so the one there is leaves bob out.
sub testSavedLoginKeepsItsSettings(t as object)
    h = household([login("ann"), login("bob")])
    bob = accountOf(h, login("bob"))
    h.rig.store("accountSettings", "autoSkipIntro|" + bob, "true")
    h.rig.store("settings", "settingsLogins", accountOf(h, login("ann")))
    h.rig.room(h.rig.used() + 10)
    h = relaunch(h)
    choose(h, "autoSkipCredits", "true")
    eq(t, "a saved login keeps its settings", h.rig.stored("accountSettings", "autoSkipIntro|" + bob), "true")
end sub

' ---------- Logins ----------

' What a restart would find signed in.
function signedIn(h as object) as string
    out = [h.rig.stored("servers", "activeId")]
    for each k in ["serverUrl", "authToken", "serverKind", "userId", "userName"]
        out.push(h.rig.stored("auth", k))
    end for
    return out.Join(" ")
end function

function signedInAs(l as object) as string
    return [l.id, l.url, l.token, "jellyfin", l.userId, l.userName].Join(" ")
end function

' From ann to bob, whose login is 80 bytes longer, with every number of bytes
' left.
sub testSwitchAtEverySize(t as object)
    ann = login("ann")
    bob = login("bob", long(87))
    for each forgets in [false, true]
        h = household([ann, bob])
        h.rig.forgets(forgets)
        size = h.rig.used()
        mixed = []
        wrong = []
        switched = 0
        for left = 0 to 130
            h.rig.room(100000)
            h.rig.call(h.settings, "Servers_activate", ["ann"])
            h.rig.room(size + left)
            entry = h.rig.call(h.settings, "Servers_activate", ["bob"])
            now = signedIn(h)
            if now <> signedInAs(ann) and now <> signedInAs(bob) then mixed.push(left)
            if (entry <> invalid) <> (now = signedInAs(bob)) then wrong.push(left)
            if entry <> invalid then switched = switched + 1
        end for
        eq(t, "switch: never half of each", mixed, [])
        eq(t, "switch: says which one it is", wrong, [])
        print "switched at "; switched; " of 131 sizes"
        eq(t, "switch: with room it does", switched > 20 and switched < 60, true)
        eq(t, "switch: both logins are still saved", ParseJson(h.rig.stored("servers", "list")), [ann, bob])
    end for
end sub

sub testSwitchRefused(t as object)
    ann = login("ann")
    h = household([ann, login("bob", long(200))])
    h.rig.room(h.rig.used() + 20)
    eq(t, "switch refused: said so", h.rig.call(h.settings, "Servers_activate", ["bob"]), invalid)
    h = relaunch(h)
    eq(t, "switch refused: ann is signed in", [h.rig.global().authToken, h.rig.global().userId], [ann.token, ann.userId])
    eq(t, "switch refused: and stored", signedIn(h), signedInAs(ann))
end sub

sub testSignInRefused(t as object)
    ann = login("ann")
    h = household([ann])
    h.rig.room(h.rig.used() + 60)
    screen = CreateObject("roSGNode", "ServerConnectionScreen")
    h.rig.call(screen, "completeLogin", [{ success: true, serverUrl: "https://new.test", accessToken: long(100), userId: "user-new", userName: "new" }])
    has(t, "sign-in refused: said so", screen.findNode("statusLabel").text, "Couldn't save the server")
    eq(t, "sign-in refused: not signed in", screen.loginSuccess, false)
    eq(t, "sign-in refused: ann still is", [h.rig.global().authToken, h.rig.global().userId], [ann.token, ann.userId])
    eq(t, "sign-in refused: and stored", signedIn(h), signedInAs(ann))
    eq(t, "sign-in refused: the list too", ParseJson(h.rig.stored("servers", "list")), [ann])
    h.rig.room(100000)
    h.rig.call(screen, "completeLogin", [{ success: true, serverUrl: "https://new.test", accessToken: long(100), userId: "user-new", userName: "new" }])
    eq(t, "sign-in with room", screen.loginSuccess, true)
    saved = ParseJson(h.rig.stored("servers", "list"))
    eq(t, "sign-in with room: saved and active", [saved.Count(), saved.Peek().id], [2, h.rig.stored("servers", "activeId")])
end sub

' Even everything else gone wouldn't make this fit.
sub testNothingDroppedInVain(t as object)
    h = household([login("ann"), login("bob", long(2000))])
    choose(h, "autoSkipIntro", "true")
    h.rig.store("accountSettings", "autoSkipIntro|1", "true")
    h.rig.store("search", "history", "[]")
    h.rig.room(h.rig.used() + 50)
    h.rig.call(h.settings, "Servers_activate", ["bob"])
    eq(t, "in vain: ann's setting", shown(h, "autoSkipIntro"), "true")
    eq(t, "in vain: a removed login's", h.rig.stored("accountSettings", "autoSkipIntro|1"), "true")
    eq(t, "in vain: the searches", h.rig.stored("search", "history"), "[]")
end sub

sub testRemoveRefused(t as object)
    ann = login("ann")
    h = household([ann, login("bob")])
    h.rig.refuse("auth")
    h.rig.call(h.settings, "Servers_remove", ["ann"])
    eq(t, "remove refused: ann is still signed in", signedIn(h), signedInAs(ann))
    eq(t, "remove refused: and saved", ParseJson(h.rig.stored("servers", "list")).Count(), 2)
    h.rig.refuse("")
    h.rig.room(h.rig.used())
    eq(t, "remove on a full Roku", h.rig.call(h.settings, "Servers_remove", ["ann"]), true)
    eq(t, "remove on a full Roku: bob is signed in", signedIn(h), signedInAs(login("bob")))
end sub

' Bob's requests would have gone out as ann.
sub testRequestsSignInRefused(t as object)
    h = household([login("ann")])
    task = CreateObject("roSGNode", "SeerrTask")
    h.rig.store("seerr", "server", "https://requests.test")
    h.rig.call(task, "SeerrStore_saveSignIn", [{ id: 1 }, "ann-session", "local"])
    h.rig.room(h.rig.used() + 30)
    h.rig.call(task, "SeerrStore_saveSignIn", [{ id: 2, name: long(100) }, long(100), "local"])
    eq(t, "requests: the session and who it is go together", [h.rig.call(task, "SeerrStore_cookie", []), h.rig.call(task, "SeerrStore_savedUser", []).id], ["ann-session", 1])
    eq(t, "requests: the next small thing is stored", canStore(h), true)
end sub

' The sync task stores the same key between this thread's Flush and its look at
' what was stored.
sub testAnotherThread(t as object)
    h = household([login("ann")])
    h.rig.store("settings", "note", "old")
    h.rig.meanwhile("settings", "note", "theirs")
    eq(t, "another thread: not called full", h.rig.call(h.settings, "Registry_write", ["settings", "note", "mine"]), true)
    eq(t, "another thread: its value stays", h.rig.stored("settings", "note"), "theirs")
end sub

' The first section's Flush has stored both, and then the second's fails.
sub testSecondFlushRefused(t as object)
    ann = login("ann")
    h = household([ann, login("bob")])
    h.rig.refuseFlush("servers")
    eq(t, "second flush: said so", h.rig.call(h.settings, "Servers_activate", ["bob"]), invalid)
    eq(t, "second flush: ann is what a restart finds", signedIn(h), signedInAs(ann))
end sub

' The tokens this Roku signed out with, in order.
function revoked(h as object) as object
    h.rig.run()
    out = []
    for each r in h.rig.sent("/Sessions/Logout")
        out.push(r.url + " " + FormatJson(r.headers))
    end for
    return out
end function

' Settings > Servers > Remove.
sub testRemoveRevokes(t as object)
    h = household([login("ann"), login("bob")])
    h.rig.call(h.settings, "openServersManager", [])
    h.rig.refuse("servers")
    h.rig.call(h.settings, "removeServer", ["bob"])
    eq(t, "remove refused: bob isn't signed out", revoked(h).Count(), 0)
    has(t, "remove refused: said so", FormatJson(h.rig.global().toastMessage), "storage for apps is full")
    h.rig.refuse("")
    h.rig.call(h.settings, "removeServer", ["bob"])
    sent = revoked(h)
    eq(t, "removed: one sign-out", sent.Count(), 1)
    has(t, "removed: at bob's server", sent.Peek(), "https://bob.test")
    has(t, "removed: with bob's token", sent.Peek(), "tok-bob")
    h.rig.call(h.settings, "removeServer", ["ann"])
    sent = revoked(h)
    eq(t, "removed the last: signed out too", sent.Count(), 2)
    has(t, "removed the last: with ann's token", sent.Peek(), "tok-ann")
    eq(t, "removed the last: the app is told", h.settings.signOut, true)
    eq(t, "removed the last: nothing is left", h.rig.stored("servers", "list") + h.rig.stored("auth", "authToken"), "")
end sub

' Settings > Sign Out.
sub testSignOutRevokes(t as object)
    h = household([login("ann"), login("bob")])
    screen = h.scene.createChild("SettingsScreen")
    dialog = CreateObject("roSGNode", "Node")
    dialog.addFields({ buttonSelected: 1, close: false })
    h.scene.dialog = dialog
    h.rig.call(screen, "onSignOutButton", [])
    sent = revoked(h)
    eq(t, "sign out: both sessions", sent.Count(), 2)
    eq(t, "sign out: the app is told", screen.signOut, true)
    eq(t, "sign out: nothing is left", h.rig.stored("servers", "list") + h.rig.stored("auth", "authToken"), "")
end sub

' Settings > Plex account > Sign Out of Plex.
sub testPlexSignOutRefused(t as object)
    plex = { id: "px", kind: "plex", name: "Plex", url: "", uri: "https://plex.test", token: "tok-px", accessToken: "tok-px", userId: "user-px", userName: "px", machineId: "mach", connections: [] }
    h = household([login("ann"), plex])
    h.rig.store("plex", "token", "tok-px")
    h.rig.refuse("servers")
    h.rig.call(h.scene, "onSignOutPlex", [])
    eq(t, "plex refused: the account stays", h.rig.stored("plex", "token"), "tok-px")
    has(t, "plex refused: said so", FormatJson(h.rig.global().toastMessage), "storage for apps is full")
    h.rig.refuse("")
    h.rig.call(h.scene, "onSignOutPlex", [])
    eq(t, "plex signed out: the account and its server are gone", [h.rig.stored("plex", "token"), ParseJson(h.rig.stored("servers", "list")).Count()], ["", 1])
end sub
