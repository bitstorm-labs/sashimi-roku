' The Watchlist page's All / Available button, on the real WatchlistScreen by
' remote key: what the strip, the Spotlight, the buttons and the focus do when
' it is pressed, that every use of a title is the shown one, and that the
' choice is kept.

sub main()
    t = { passed: 0, failed: 0 }
    testPress(t)
    testSpotlight(t)
    testNothingAvailable(t)
    testNoButton(t)
    testRemove(t)
    testRemovedTitle(t)
    testReload(t)
    testLastOneLeaves(t)
    testHighlight(t)
    testRequestedCheck(t)
    testRemembered(t)
    testStorageFull(t)
    testOtherPage(t)
    finish(t)
end sub

' ---------- The page ----------

function title(id as string, itemId as string) as object
    return { id: id, type: "Movie", title: "T " + id, year: 2020, tmdbId: Asc(id).ToStr(), itemId: itemId }
end function

' a, c and e are on the server, b and d are not.
function mixed() as object
    return [title("a", "ia"), title("b", ""), title("c", "ic"), title("d", ""), title("e", "ie")]
end function

sub serve(rig as object, entries as object)
    rig.on("GET", "/SashimiLists/Watchlist", [{ body: { entries: entries, cardDismissed: true } }])
end sub

function open(entries as object, rig = invalid as dynamic) as object
    if rig = invalid
        rig = newRig()
        rig.store("auth", "serverUrl", "https://home.test")
        rig.store("auth", "authToken", "tok")
        rig.store("auth", "userId", "u1")
    end if
    rig.on("GET", "", [{ code: 404 }])
    rig.on("POST", "", [{ code: 404 }])
    rig.on("DELETE", "/SashimiLists/Watchlist/Items/", [{ code: 204 }])
    rig.on("GET", "/SashimiLists/Watchlist/Details", [{ code: 404 }])
    rig.on("GET", "/SashimiLists/Config", [{ body: {} }])
    rig.on("GET", "/Items?Ids=", [{ body: { Items: [] } }])
    serve(rig, entries)
    scene = CreateObject("roSGNode", "MainScene")
    rig.run()
    p = { rig: rig, scene: scene }
    p.screen = openPage(p)
    return p
end function

function openPage(p as object) as object
    screen = CreateObject("roSGNode", "WatchlistScreen")
    p.scene.appendChild(screen)
    screen.setFocus(true)
    p.rig.run()
    return screen
end function

function buttons(p as object) as object
    return p.screen.findNode("buttons")
end function

function row(p as object) as string
    out = []
    for each d in buttons(p).buttonDefs
        out.push(d.kind)
    end for
    return out.Join(",")
end function

function labelOf(p as object, kind as string) as string
    for each d in buttons(p).buttonDefs
        if d.kind = kind then return d.label
    end for
    return ""
end function

' The button drawn as focused: the one OK would press.
function highlighted(p as object) as string
    cells = buttons(p).findNode("row")
    for i = 0 to cells.getChildCount() - 1
        if Instr(1, cells.getChild(i).getChild(0).uri, "_focus") > 0 then return buttons(p).buttonDefs[i].kind
    end for
    return ""
end function

function strip(p as object) as string
    out = []
    content = p.screen.findNode("grid").content
    for i = 0 to content.getChildCount() - 1
        out.push(content.getChild(i).title.Mid(2))
    end for
    return out.Join("")
end function

function spot(p as object) as object
    return p.screen.findNode("spot").info
end function

' As on a Roku once a poster has focus.
sub moveTo(p as object, index as integer)
    p.screen.findNode("grid").setFocus(true)
    p.rig.call(p.screen, "focusZone", ["grid"])
    p.screen.findNode("grid").itemFocused = index
end sub

' Up from the posters, along the row to that button, OK.
sub press(p as object, kind as string)
    p.rig.call(p.screen, "focusZone", ["buttons"])
    defs = buttons(p).buttonDefs
    for each d in defs
        p.rig.press(buttons(p), "left")
    end for
    for each d in defs
        if d.kind = kind then exit for
        p.rig.press(buttons(p), "right")
    end for
    p.rig.press(buttons(p), "OK")
    p.rig.run()
end sub

function text(p as object) as string
    label = p.screen.findNode("statusLabel")
    if not label.visible then return ""
    return label.text
end function

' ---------- The tests ----------

sub testPress(t as object)
    p = open(mixed())
    eq(t, "all at first", strip(p), "abcde")
    eq(t, "the button before + Add", row(p), "play,shuffle,filter,add,options")
    eq(t, "says what it does", labelOf(p, "filter"), "Available Only")
    p.rig.forget()
    press(p, "filter")
    eq(t, "the server's titles, in order", strip(p), "ace")
    eq(t, "the button turns it off now", labelOf(p, "filter"), "Show All")
    eq(t, "focus stays on it", highlighted(p), "filter")
    eq(t, "and in the row", buttons(p).isInFocusChain(), true)
    has(t, "the count", spot(p).headline, "3 of 5 titles")
    eq(t, "nothing is asked for it", p.rig.sent("/SashimiLists/Watchlist").count(), 0)
    p.rig.press(buttons(p), "OK")
    eq(t, "all again", strip(p), "abcde")
    has(t, "the count as before", spot(p).headline, "5 titles")
    hasNot(t, "without the of", spot(p).headline, " of ")
    eq(t, "focus still on it", highlighted(p), "filter")
end sub

sub testSpotlight(t as object)
    p = open(mixed())
    moveTo(p, 2)
    press(p, "filter")
    eq(t, "the same title", spot(p).title, "T c")
    eq(t, "the strip is on it", p.screen.findNode("grid").jumpToItem, 1)
    press(p, "filter")
    eq(t, "and back", spot(p).title, "T c")
    eq(t, "at its old place", p.screen.findNode("grid").jumpToItem, 2)

    moveTo(p, 3)
    eq(t, "a title that is not on the server", spot(p).title, "T d")
    press(p, "filter")
    eq(t, "filtered out: the first one", spot(p).title, "T a")
    eq(t, "its own button leads", row(p), "play,shuffle,filter,add,options")
    eq(t, "focus stays although the row changed", highlighted(p), "filter")

    ' OK on a poster opens the title drawn there.
    moveTo(p, 1)
    eq(t, "the second one shown", spot(p).title, "T c")
    p.screen.findNode("grid").itemSelected = 1
    eq(t, "OK opens it", p.screen.selectedItem.Id, "ic")
    press(p, "play")
    eq(t, "Play plays it", p.screen.playItem.item.Id, "ic")
end sub

sub testNothingAvailable(t as object)
    p = open(mixed())
    press(p, "filter")
    serve(p.rig, [title("b", ""), title("d", "")])
    p.rig.call(p.screen, "load", [])
    p.rig.run()
    eq(t, "no posters", strip(p), "")
    eq(t, "says why", text(p), "Nothing on your Watchlist is on this server yet.")
    eq(t, "the button leads", row(p), "filter,add,options")
    eq(t, "and has focus", highlighted(p), "filter")
    has(t, "none of two", spot(p).headline, "0 of 2 titles")
    eq(t, "no title in the Spotlight", spot(p).title, "")
    p.rig.press(buttons(p), "down")
    eq(t, "Down has nowhere to go", buttons(p).isInFocusChain(), true)
    p.rig.press(buttons(p), "OK")
    eq(t, "OK shows all", strip(p), "bd")
    eq(t, "and the text goes", text(p), "")
    eq(t, "nothing to filter: no button", row(p), "signin,add,options")
end sub

sub testNoButton(t as object)
    eq(t, "all on the server", row(open([title("a", "ia")])), "play,shuffle,add,options")
    eq(t, "none on the server", row(open([title("b", "")])), "signin,add,options")
    p = open([])
    eq(t, "empty", row(p), "add,options")
    has(t, "and its own text", text(p), "Nothing on your Watchlist yet.")
end sub

sub testRemove(t as object)
    p = open(mixed())
    press(p, "filter")
    moveTo(p, 1)
    p.rig.call(p.screen, "showOptions", [])
    p.scene.dialog.buttonSelected = 0
    p.scene.dialog.buttonSelected = 1
    p.rig.run()
    gone = p.rig.sent("/SashimiLists/Watchlist/Items/")
    eq(t, "one removal", gone.count(), 1)
    has(t, "of the title shown", gone[0].url, "/Items/c")
end sub

' The one that took its place, as without a filter.
sub testRemovedTitle(t as object)
    p = open(mixed())
    press(p, "filter")
    moveTo(p, 1)
    serve(p.rig, [title("a", "ia"), title("b", ""), title("d", ""), title("e", "ie")])
    p.rig.call(p.screen, "load", [])
    p.rig.run()
    eq(t, "still filtered", strip(p), "ae")
    eq(t, "the next title", spot(p).title, "T e")
end sub

sub testReload(t as object)
    p = open(mixed())
    press(p, "filter")
    moveTo(p, 1)
    ' b has arrived on the server.
    serve(p.rig, [title("a", "ia"), title("b", "ib"), title("c", "ic"), title("d", ""), title("e", "ie")])
    p.rig.call(p.screen, "load", [])
    p.rig.run()
    eq(t, "it joins the others", strip(p), "abce")
    eq(t, "the Spotlight stays on its title", spot(p).title, "T c")
    eq(t, "the strip too", p.screen.findNode("grid").jumpToItem, 2)
end sub

' The posters have focus when the last of them goes.
sub testLastOneLeaves(t as object)
    p = open([title("a", "ia"), title("b", "")])
    press(p, "filter")
    press(p, "add")
    moveTo(p, 0)
    serve(p.rig, [title("b", "")])
    p.rig.call(p.screen, "load", [])
    p.rig.run()
    eq(t, "focus goes to the buttons", buttons(p).isInFocusChain(), true)
    eq(t, "to the filter's", highlighted(p), "filter")
end sub

' A row drawn again under the viewer keeps the button they had moved to, not
' the one they pressed last.
sub testHighlight(t as object)
    p = open(mixed())
    moveTo(p, 1)
    press(p, "filter")
    press(p, "filter")
    p.rig.press(buttons(p), "right")
    eq(t, "on + Add", highlighted(p), "add")
    p.rig.call(p.screen, "setButtons", [[{ kind: "requested", label: "Requested" }, { kind: "filter", label: "Available Only" }, { kind: "add", label: "+ Add" }]])
    eq(t, "still on + Add", highlighted(p), "add")
end sub

' Requested pills are for the whole list, so Show All has them at once.
sub testRequestedCheck(t as object)
    p = open(mixed())
    press(p, "filter")
    p.rig.global().seerrState = "signedIn"
    p.rig.call(p.screen, "checkRequested", [])
    asked = p.screen.findNode("seerrTask").request
    eq(t, "asked about the hidden titles", asked.items.count(), 2)
    p.screen.findNode("seerrTask").response = { action: "watchlistStatus", success: true, requested: [] }
    eq(t, "the answer keeps the filter", strip(p), "ace")
end sub

sub testRemembered(t as object)
    p = open(mixed())
    press(p, "filter")
    p.rig.restart()
    p = open(mixed(), p.rig)
    eq(t, "after a restart", strip(p), "ace")
    eq(t, "with its button", labelOf(p, "filter"), "Show All")
    press(p, "filter")
    p.rig.restart()
    eq(t, "and all again", strip(open(mixed(), p.rig)), "abcde")
end sub

sub testStorageFull(t as object)
    p = open(mixed())
    p.rig.refuse("settings")
    press(p, "filter")
    eq(t, "works all the same", strip(p), "ace")
    p.screen = openPage(p)
    eq(t, "and lasts until the app closes", strip(p), "ace")
end sub

' The menu's page stays alive behind the one opened from Lists.
sub testOtherPage(t as object)
    p = open(mixed())
    first = p.screen
    p.screen = openPage(p)
    press(p, "filter")
    p.screen = first
    first.setFocus(true)
    p.rig.run()
    eq(t, "the other page follows", strip(p), "ace")
end sub
