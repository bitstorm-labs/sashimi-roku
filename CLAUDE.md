# Sashimi for Roku — working notes

A Roku (BrightScript / SceneGraph) client for Jellyfin. Sibling clients live in
`sashimi-apple` (tvOS/iOS) and `sashimi-android`; this repo is standalone but
aims for visual parity with the tvOS app. Public repo: no IPs, hostnames,
tokens or household names in docs, code comments or tests.

## Commands

```bash
npm run lint      # bsc --create-package=false — real static analysis, no zip
npm run build     # bsc
npm run package   # build + copy to sashimi.zip
npm run dev       # package + sideload (needs ROKU_DEV_TARGET / ROKU_DEV_PASSWORD)
```

`npm test` transpiles and then runs `tests/*Tests.brs` off-device with the
`@rokucommunity/brs` interpreter (`tests/run.js`). It covers **pure logic only**
— today `source/utils/StreamQuality.bs` (quality tiers, step-down ladder, probe
arithmetic, the device profile's audio codecs and channel cap (DTS
only when `dtsToOutput` finds both the Roku's passthrough answer and the
HDMI sink's own list say 5.1 DTS; TrueHD, which Roku calls "mat", never), its H.264 bit depth / profile / level (5.1, else 4.2, else 4.1)
conditions, its HEVC VideoRangeType list and HLS video codecs, the static
stream url's extension, and adaptive Auto: the Wi-Fi ceiling, remembered
link readings standing in for a probe that got none, the step-back-up
decision) and `source/utils/Confirm.bs` (destructive-confirmation button
order: `StandardMessageDialog` focuses its first button, so Cancel goes first)
and `source/utils/NextEpisode.bs` (the end-of-episode Up Next screen: next
episode across seasons, countdown/Skip/Cancel state machine, screen text;
and during playback `around`: the previous and next episode and the season's
list for the player's Previous / Next buttons and Episodes menu, a season read
in pages of 500 at most and the other seasons only at the edge of this one; the
player asks on a task of its own, `nearTask`, so nothing waits behind it)
and `source/utils/HeroTrailer.bs` (the detail-screen hero trailer: whose
trailer a screen plays, movies to their end vs the series' 10-40 s clip,
the fade point, once-per-visit ownership, when a trailer that follows
the theme song readies its stream)
and `source/utils/ContinueWatching.bs` (the row's merge and order, the
plugin row, and Remove from Continue Watching: what a removal clears or
hides, the local hide list and when an entry goes stale, Home's options menu)
and `source/utils/ShowStatus.bs` (the show-status badge on series, season
and episode screens: the series' `Status` to Continuing / Ended / Upcoming,
nothing otherwise, drawn as the media chips' rounded rectangle) and
`source/utils/DetailActions.bs` (the detail action row, the More menu with
Go to Series / Go to Season N / admin-only Add to Channel, then Apple's
Full Overview / File Info / Refresh Metadata (administrators) / Delete (the
item's server-side `CanDelete`), their routes and result toasts, the season
chip's `*` menu) and `source/utils/FileInfo.bs` (More > File Info's lines:
path or "Path not available", container / size / bitrate, one line per
video, audio and subtitle stream) and `source/utils/SeasonPage.bs` (the Season page: next unwatched
episode to play or resume, E1 once all are watched, Mark Season Watched vs
Unwatched, the "Season N • X episodes • Y of X watched" line) and
`source/utils/DetailNav.bs` (a detail screen's Series button pops back to
that series when it is already on the stack, else reloads in place, so Back
never shows the same series twice) and `source/utils/DetailLayout.bs` (where a detail
screen's rows start, and the "Spotlight" backdrop every detail page shares
with the Spotlight list page through `SpotlightBackdrop`: its region, its left
and bottom fades, the rows over the faded part, a wide banner fitted, the hero
trailer's own box) and `source/utils/Fades.bs` (the home hero's "Lightest" backdrop
fade: left 0-10% of the image's width, bottom 92-100% of its height; the
home hero sizes its fades from it and sits flush top-right however wide its
art is (`flushShift`)) and `source/utils/SeriesMeta.bs` (the series meta line,
"1 Season" vs "7 Seasons") and `source/utils/ImageUrl.bs` (image urls
carry Jellyfin's `&tag=`, read off the right ImageTags / Parent*ImageTag
field, so a replaced image gets a new url instead of a cached stale copy;
a Watchlist title's TMDB backdrop asked for at w1280, not the original)
and `source/utils/RowWindow.bs` (the leftmost visible card of a floatingFocus
episode row, where focus lands on entering it) and `source/utils/SkipPill.bs`
(the player's skip pill: label, m:ss left, the fill's share of the segment,
which Auto-Skip setting a segment follows -- Intro + Recap, Credits + Preview,
as on Apple and Android -- and which items ask for segments: movies too)
and `source/utils/StreamLine.bs` (the player's top info lines, Apple's
PlayerInfoBar strings: "S1:E1 · Title", then date · Finishes at ·
the delivery chip "Converted → H264 8 Mbps (bitrate limit)" with its
green/yellow/orange dot)
and `source/utils/PlayingQuality.bs` (the line under the player's clock,
"4K · Dolby Vision · Atmos": Apple's PlayingBadges rules, what each server's
stream answer says for them, and which parts go first when room is short; its
`CanDecodeAudio` `Atmos` key is not in Roku's reference, so it only counts
together with `IsPassthruCodecActive`)
and `source/utils/AdminDash.bs` (the admin Dashboard: the play-mode
badge truth table shared with Apple/Android, plain-words transcode reasons,
the admin gate, IP redaction, the 85% storage warning, bitrate sums, health
and activity rows, the cards' stable order, and the OpsDec-style stream
card: state dot, SxxEyy, source → output pills, speed, HW, Local/Remote) and `source/utils/RemoteControl.bs`
(Jellyfin remote control: the /socket url, the capabilities body, server
messages to Stop / DisplayMessage / keep-alive / ignore, keep-alive timing,
reconnect backoff, the Roku OS 16 gate, and the message card's width from its measured lines: `messageBox`, `messageLines`) and `source/utils/WatchState.bs`
(watched state: the `/UserPlayedItems` route with its legacy fallback, when a
detail screen coming back to the front is stale, and whether a re-read episode
list patches the row in place, rebuilds it, or is ignored) and
`source/utils/RailItems.bs` (Settings > Home & Side Menu: which destinations
the side menu lists and in what order -- exactly the list's order, so the
menu matches Home's rows, which Home also draws in that order -- Home first
and Settings last always, new libraries shown, stale ids ignored, the
editor's two columns, the Requests Home row after Continue Watching on
migrated orders, the menu-only Search, Lists, Watchlist and Dashboard, the
fresh-install default (Search, Watchlist, SashimiTV, libraries, Lists,
Requests, Dashboard), the one-time move of Search to the top with the
Watchlist under it for orders saved before Search was in the list, and
Requests and the Dashboard only while available and kept aside in the
editor until they are) and `source/utils/Wrapped.bs` (Sashimi Wrapped: the
plugin's 404, when the Home tile and Settings entry show, the Roku zone to IANA,
which cards play, their copy and palette, the story clock) and
`source/utils/Seerr.bs` with `SeerrSeasons.bs` (Seerr requests, Apple's
vectors: permission bits, the poster pill, request states and their lines,
Home's requests row, the Requests list's filter / scope / actions / paging,
Discover, the quota line, Search's "Not in your library" merge, the season
picker, the wire's queries and bodies, the session cookie, the launch and
401 checks, the Plex code poll: a check that never answers times out, a
PIN read that fails says so) and
`source/utils/SharedLists.bs` (shared lists: a list's creator from its
self-share, S1:E1 shown as its series, repeats once, the subscriptions codec
for DisplayPreferences `sashimi-lists`, "N new", subscribe/markSeen/prune, and
where a new subscription's Home row goes; same vectors as Apple and Android)
and `source/utils/ListsModel.bs` (shared lists between server and screens:
cards from a list's viewer-filtered entries, counts that never read
`ItemIds`, a show's first-episode anchor, the duplicate check, the
DisplayPreferences body that keeps other keys, the 404 prune, creators'
names, the owner (the Sashimi Lists plugin first, then the self-share, then
`/Playlists/{id}/Users/{me}`; your own wiped self-share is put back), the
poster-stack cover's first three titles, the Public toggle's re-read and single re-apply (the
screen's timer asks `publicCheck`; the task never sleeps), which lists skip the
playlist read (`needsPlaylistInfo`: the plugin names someone else) and the
Lists page's 50-list cap (`capLists`), the copy
("Your list: ..." on your own Home row), the create body that never carries items (12.4 drops the
self-share otherwise), the Edit List menu, Home rows for
subscriptions and where they sit, and the owner's moves)
and `source/utils/Watchlist.bs` (the Watchlist: the plugin's 404, which
titles qualify, add bodies from a library item or a Seerr title, the
any-agreeing-id check, tiles and their pills, what OK does, the Plex card,
line and `*` menu, link and auto-link outcomes (never after someone
disconnected: `plexOptedOut`), Settings > Plex, the Lists card's tagged
posters (dimmed when not on the server), that Connect Plex needs no
Seerr server (`Seerr.plexCheckRoute`), and Watchlist v2 (plugin 0.3+, a 404
hides each part): + Add's search and its two groups, the title page for a
title not on the server (`/Details`, its line and buttons, and its header
split like a movie's detail page: meta line, score, rating and genre chips), and the Requests
address the server sets (`/SashimiLists/Config`, `Seerr.effectiveServer`), and
the page's All / Available button: what is shown, when the button is there,
where the Spotlight goes; the choice is one for the device (`AppSettings`
`watchlistFilter`, for the session in `m.global.watchlistAvailableOnly`), and
the screen indexes `m.shown`, never the whole `m.entries`)
and `source/utils/ListLayout.bs` (how every list looks: the Lists page's
"Poster stack" cover -- its 0-3 layers and their fan on focus -- and the
"Spotlight" list page: the focused title's meta line, backdrop, headline
and button (Play / Resume / Request / Requested / Sign in to Requests),
the list's and the Watchlist's button rows, and Up/Down between the Plex
card, the buttons and the one-row poster strip).
`source/utils/SettingsSync.bs` is settings sync across devices (DisplayPreferences
`sashimi-settings`, the shared V1-V14 vectors): each setting's `{"v","t"}`
entry (t is epoch ms, a LongInteger: kept as digits, never through FormatJson),
newest-t-wins reconcile (a value nobody changed since has no stamp and is
never written; it was seeded at stamp 1 once; what an earlier version had only seen, `seen`,
decides what is news and never causes a write), the body that keeps other keys,
`homeRowOrder` <-> the shared `homeRows` layout and (phase 2, vectors S1-S6)
the `sideMenu` combined order with each destination's `rail` as `menu` (both
keys applied as one config, the newer one deciding the rows' order; Downloads
and unknown ids carried through on write; `layoutChanges` says which key an
editor save stamps), and the Resume Threshold options and default (unset is
30 s). `SettingsSyncLocal` holds the registry side (its `layoutConfig()` is
`RailItems.withBuiltIns`'d so a synced order never fights the Search
migration) and
`SettingsSyncTask` (owned by MainScene) every request; a change goes
through `SettingsSyncLocal.choose` (or `saveLayout`), which stores the value and
its stamp together or neither, and only then asks for a sync.
`source/utils/AccountSettings.bs` is where those settings, `homeRowOrder` and
the stamps live: one set per login (`<setting>|<account>`, a short number made of the user and
the server, so signing out and in again is no change), so nobody's choices are
shown or written as another's. The registry is small (count on 16 KB):
defaults aren't stored, the config is packed (`RailItems.packed`), a write can
fail (`SettingsSyncLocal.choose` says so) and `Registry.writeAll` drops
settings, a removed login's first, before it fails a sign-in. Never `Write` to a
section directly: on a full registry (measured, OS 16.0.4) `Write` says true,
`Flush` false, and the value stays in memory and fails every later `Flush` of
any section. `Registry.writeAll` takes all its changes, across sections, or puts
back what was there, and leaves 16 bytes free, since with 0 to 3 left `Flush`
can say true and store nothing. What belongs together (a login, its list entry
and `activeId`) goes in one call, and a caller given false changes nothing else. Never read or write a synced key
through `Registry` directly: `AppSettings.read` / `write` pick the account,
the sync task names the one its request is for, and Home the one it was built
for. The update hands the old device-wide values to every login saved then and
deletes them; a later login starts from the defaults. A new synced key also
goes into `AccountSettings.KEYS`, and at the end of `SettingsSync.specs()`.
`source/utils/PlayerSession.bs` decides which API answers a player that has
already closed still acts on (only the watch-state writes; never anything
that would start the Video node again off-screen) and which position it
remembers while a restart is pending (`trackedPosition`: the resume point,
never the stopped node's 0), when a direct-played file is running without sound and must be transcoded (`silentFile`: Roku raises no error for it), and the player's other pure decisions: its
request queue (one waiting progress report, the newest; stream requests and
encode stops ahead of the rest), a stream answer superseded by a newer
request (not played, its encode stopped) and the trickplay resolution whose
whole sheet fits the 2048 px texture limit, and what closing or ending playback reports (`closeAction`, `stopPlan`, `afterEnd`: a stop only if a start was sent, a channel never marks anything played). `source/utils/PlaybackAsk.bs` is what the Jellyfin handler decides around PlaybackInfo (when there is no cap, the audio track's place in the file, when to ask for a copy instead). `source/utils/DeviceProfile.bs` builds the PlaybackInfo DeviceProfile from the device's capabilities (JellyfinApi passes `rokuCapabilities()`). `source/utils/Ui.bs` holds the shared `font` (cached per component), `label` and `rect` builders; `source/utils/UrlEncode.bs` percent-encodes ids that go into a url (`list` keeps a comma list's commas); every id or enum JellyfinApi, ListsApi, DetailActions and SeerrTask put into a path or query goes through it (`tests/apiPaths.js`, part of `npm test`, reads those files for one that doesn't; only known counters may skip it with `.toStr()`). `source/utils/RatingChip.bs` is the library and Home cards' rating chip: which rating (the series' on an episode card) and its one-decimal text. `Http`'s address helpers, `SignInError` (wording and the http to https probe decision), `ViewMode`, `YouTube`/`Quality`, `Reminders`, `ChannelManagement` and the pure half of `Servers` each have a suite. `source/utils/TaskGuard.bs` keeps the API tasks
answering: a handler that throws still answers `success: false` with its
action and context, and a task loop works on the request its field event
carried, never a re-read. `source/utils/ScreenTasks.bs` is what MainScene's
reaper stops when a screen is retired: every task node under it, whatever its
id (`tests/tasks.js` fails on a Task component it doesn't list), and when
(`reapDue`: after 5 s, once the tasks' `busy` has been false two ticks
running, 90 s at most, so a last report on a slow server finishes). A
screen that observes `m.global` declares a `retired` field that
`retireScreen` sets, and unobserves each of those fields there
(`tests/globalObservers.js`, part of `npm test`).
`source/utils/TrackMemory.bs` is Apple's PlaybackTrackMemory: the player's
subtitle/audio picks by content, kept per item and per series (Plex keys
scoped by server), 12 h lifetime, 20 entries, matched into another episode's
tracks the way Apple matches, Off kept as a pick. `source/utils/SearchServers.bs`
is Search across every added server (Jellyfin and Plex): which servers are
asked and with what login, and Apple's cards -- one per title across servers
(type | year | folded name), first-appearance order in saved-server order,
Movies then TV Shows then other, the active server's copy first, "N servers",
and what OK does (`openAction`: never a switch on one press -- another
Jellyfin server's copy opens pinned, another Plex server's asks first).
`source/utils/PlexSearch.bs` is what a Plex server's search contributes:
`/hubs/search` also answers with titles related by a person, genre or fuzzy
spelling, so only movie and show hub items whose title (or original/sort
title) contains the query, folded like `Filmography.nameKey`, are kept.
`source/utils/ServerPlugins.bs` is Settings > Server Plugins (Apple's
ServerPluginCatalog vectors: Jellyfin's PluginStatus by name or index, GUID
then name matching, the four-part version trimmed, the skip-segment roll-up,
probe status codes, the "5 of 5 found on <server>" value);
`source/utils/Licenses.bs` is Settings > Licenses (what the package bundles,
`licenses/*.txt`, and the screen-sized paragraph blocks -- its suite reads the
texts out of the staged package); `source/utils/ServerSwitch.bs` is Switch
Server's "More Plex servers" (the account's unsaved servers, their labels,
the dialog's rows, when plex.tv is asked and whose answer is kept).
`source/utils/LibraryView.bs` is a library's view mode (#140, Apple's
LibraryViewMode: Poster, Thumbnails, Info List, List, then the issue's Big
List and Banner), remembered per user per
library on the device and not synced: the grid geometry and item component
per mode, the art each mode asks for and at what width, the Info List line,
and the `*` menu's View dialog. LibraryScreen swaps its MarkupGrid node when a
mode needs another item component (`LibraryThumbItem`, `LibraryRowItem`,
`LibraryBannerItem`); a retired grid stays in the tree, hidden, because a
closing dialog hands focus back to the node that had it, and a removed node
takes the remote with it (`onFocusDelegate` forwards it to the live grid).
`source/utils/GuideWindow.bs` is where the Stations guide's time window
starts after a reload (kept unless it is the first load or already past)
and which jump chip stays picked.
`source/utils/ServerClock.bs` is the time by the server's clock, which the
channel schedule runs on: every answer that gives it away (`getNowPlaying`,
`doGetGuide`) corrects `m.global.serverClock`, and whatever holds a
programme's times against "now" (guide, break card, station banner,
reminders) asks `ServerClock.now()`, never roDateTime.
`source/utils/Exif.bs` reads a JPEG's EXIF orientation from its first bytes and the Poster rotation that draws it upright: Jellyfin serves a user's avatar as the uploaded file whatever size is asked for, and Roku ignores the tag, so the side menu's `getAvatar` saves the file to tmp:/ and turns it.
`source/utils/Entities.bs` decodes the HTML character references some
metadata leaves in overviews (`&#34;`, `&#39;`, `&amp;`) before they are drawn.
`source/utils/PlainHttp.bs` decides when a Jellyfin sign-in warns first: a
password sent over plain http to a host off the local network (the host test
is `StreamQuality.isLocalServer`); the dialog is Cancel-first like `Confirm.bs`.
Quick Connect asks the same before it requests a code (its own message: no
password goes out, but the session comes back over that connection).
`TaskGuard.holdsPassword` lets a screen clear a task's `request` field once a
sign-in is answered, so a password doesn't stay readable there.
`source/utils/Redact.bs` masks api_key / X-Plex-Token style parameters: wrap
any url or player error a DEBUG print shows in `Redact.secrets(...)`.
`source/utils/Http.bs` sends every Jellyfin and Plex request through one
`Http.transfer` (a timeout cancels the transfer, whatever the verb); its suite
covers how a body is read (`jsonBody`: a BOM stripped, a 204 never parsed) and
`idChunks`, the 50-id groups `getItemsByIds` asks in.
`ImageUrl.tmdbSized` fetches a Watchlist plugin image only over https from a
host off the local network (`ImageUrl.isProviderImage`).
The Requests address a Jellyfin server sets (`/SashimiLists/Config`) is
stricter: plain http only for a literal private address or a `.local` name
(`Seerr.plainHttpAllowed`), and before a Plex token or Seerr password goes to
it the viewer confirms that exact address once (`Seerr.credentialsNeedConfirm`,
Cancel-first); SeerrTask refuses a sign-in whose address changed since the
viewer chose it (`Seerr.signInRefusal`). `tests/manifest.js` (part of
`npm test`; CI also runs it with `--manifest` on the manifest packed in
sashimi.zip, and the release job, which ships that exact tested zip rather
than rebuilding the tag, adds `--tag`) fails unless the manifest says
`bs_const=DEBUG=false` and its version matches package.json and the tag.
`tests/playerRestarts.js` reads PlayerScreen for the shape of a stream
restart: every one goes through `restartFrom` (start point, stop the node, then
ask), each new item calls `resetRetries`, and `audioTrack` is set after the
content (Roku drops it when set before).
`npm run deploy` is `scripts/sideload.js` (the dev password stays in the
environment, off any command line); `scripts/package-signed.sh` quotes its
passwords for curl's config with `scripts/curlcfg.sh` (`tests/curlcfg.js`
sends awkward passwords through a real curl).
`source/utils/HomeLoad.bs` is how Home loads (Continue Watching drawn first,
the hero and the other rows joining as they land; the 30 s refresh patching
only Continue Watching in place), what a failed fetch leaves on screen (the
last good answer, else a hidden row), which series a Recently Added row still
looks up, where a late row goes and where focus follows it; `Quality.slim`
stamps the quality badge on list items in the task and drops their
MediaStreams. A failed request answers `success: false` from every
JellyfinApi/PlexApi handler; only a plugin route's 404 is an empty success.
`SASHIMI_TEST_SUITE=<file> SASHIMI_TEST_MODULE=<brs>` runs one suite against a
mutant build, to prove a test fails on the code it is meant to catch (a suite
that loads several modules swaps only the one with the mutant's file name). Nothing that touches a SceneGraph node, the registry or the network
can run there; that is what `tests/rig/` is for (below). Two interpreter traps: it exits 0 on a script
error (the runner requires an explicit `ALL PASSED`), and a 10-digit integer
literal is not an Integer there.

`tests/rig/` is the task-thread harness, also part of `npm test`
(`node tests/rig/run.js [suite]`). `roku.js` loads the whole staged app into the
same interpreter and adds what it lacks: `roUrlTransfer` with scripted answers,
the registry, a describable device, a clock that only moves when something
waits, Task nodes and a field-only Video node. Its suites run the real code end
to end: `JellyfinStreamTests` and `PlexStreamTests` (every PlaybackInfo / decision
request a stream takes, second asks included, and the answer the player gets),
`PlayerTests` (restarts, picks and retries through PlayerScreen, by remote key),
`EpisodeSwitchTests` (Previous / Next Episode and the Episodes menu, on both
servers), `ChannelClockTests` (channels on a device whose clock is off), `DeepLinkTests` (MainScene's launch args to a playing Video or the error, and
the Plex address race), `SettingsAccountsTests` (several people on one Roku),
`FullRegistryTests` (storage nearly full; `rig.room`, `rig.restart`) and
`WatchlistPageTests` (the Watchlist page's All / Available button by remote key). A test scripts answers with `rig.on(method, urlPart,
[...])`, lets the tasks work with `rig.run()` and reads what went out with
`rig.sent(urlPart)`. Only `JellyfinApi` tasks run; timers fire when a test sets
`fire`. A task handles its latest request per `run()`, and its answer reaches
the screen after it has finished. It proves which requests go out and what the
nodes are given, never that a Roku plays the stream or draws the screen.
`SASHIMI_TEST_APP=<dir>` runs a suite on another staged app (a mutated copy of
`out/`). Assigning to `m` inside a function works on a Roku but not in brs.

Always run `npm run lint` and `npm test` before committing. Both must be clean.

## Languages

English, German, Spanish, French, Brazilian Portuguese and Japanese, the
Apple app's set (its String Catalogs were the starting point, so the two
read alike). English is the source text: every user-visible string is
`tr("English text")` with a **string literal** argument, and Roku reads
`locale/<xx_YY>/translations.ts` for the device's language. Roku matches the
locale id exactly, so Spanish ships as `es_ES` and `es_MX`, French as `fr_CA`
and `fr_FR` (each copy identical to its main file); `ja_JP` is there for the
day Roku offers Japanese (it is not among the locales Roku documents).
There is no English file.

- Text with a value in it is a template so a language can reorder it:
  `tr("Season %1").Replace("%1", n)`, or `I18n.fmt(tr("%1 of %2"), [a, b])`
  for two or more (fmt never re-reads a value, so a title "%2" stays).
  Dates, months and weekdays come from `source/utils/I18n.bs`; only it may
  hold a template that is nothing but placeholders ("%1 %2, %3").
- A count goes through `I18n.count(n, tr("1 title"), tr("%1 titles"), tr("0
  titles"))`: the text for 0 only where 0 can be shown (French and Portuguese
  write it like 1). Never put a word such as "your server" into a template;
  write the whole sentence as its own string. `tests/CountsTests.brs` checks
  both in every language.
- A source text has one translation wherever it appears (no contexts), and
  English shows the source itself, so a key can't carry a disambiguator.
- SceneGraph XML attributes are never translated: set `text` / `title` in
  `init()`. Stored values (registry, sync, server bodies) stay English;
  translate where they are shown, and never pick an action by its label.
- `tests/i18n.js` (part of `npm test`) fails on a non-literal `tr()`, an XML
  or `.text = "..."` English literal, a string missing from or unused in a
  locale file, a dropped placeholder, malformed XML or a regional copy that
  drifted. `node tests/i18n.js --list` prints every string with where it's
  used. To add strings, write `{ "English": { "de", "es", "fr", "pt-BR", "ja" } }`
  to a JSON file and run `node scripts/i18n.js that.json`: it merges, sorts,
  escapes, drops unused entries and refreshes the regional copies.
  `tests/I18nTests.brs` runs once per locale against the staged files, so a
  file Roku couldn't read fails there too.
- Size anything that holds text from the drawn text, never from its
  character count ("52 + Len * 13" fitted English and clipped German):
  `source/utils/Measure.bs` measures in the label's font on a detached probe
  Label (no render pass needed), and `Measure.clamp` caps it so a very long
  translation ellipsizes instead of pushing a row off screen. Settings rows
  share their width between title and value with `Measure.split`.
- To see a language without changing the Roku's language,
  `scripts/package-locale.sh de_DE` builds `out/sashimi-roku-de_DE.zip` with
  that file copied into the English locale folders, then sideload it. tr()
  can't be pointed at another locale at run time (no API sets it and the
  built-in can't be replaced), so a registry override isn't possible. Never
  ship that zip.

## Claude Code helpers

`.claude/` holds this repo's automation (committed; `settings.local.json` is
personal and gitignored):

- **`/sideload`** — lint, package, push to the dev Roku, screenshot the result
- **`/ship`** — bump `build_version` and tag; the off-repo signer then sends the signed `.pkg` (`scripts/package-signed.sh` is the manual fallback)
- A `PostToolUse` hook runs `npm run lint` after every `.bs`/`.xml` edit, so a
  syntax error surfaces at the edit instead of at commit time.

## Dev device

Set `ROKU_DEV_TARGET` (the dev Roku's address) and `ROKU_DEV_PASSWORD` in your
shell. Keep the password in your keychain, not in this repo.

```bash
# sideload
curl --digest -u "rokudev:$ROKU_DEV_PASSWORD" -F mysubmit=Replace -F archive=@out/sashimi-roku.zip \
     http://$ROKU_DEV_TARGET/plugin_install

# screenshot (graphics plane only, never captures video).
# passwd MUST carry the dev password: an empty field returns a 35-byte 404
# body that saves as a "blank screenshot", which reads as a black screen
# rather than a failed command.
curl --digest -u "rokudev:$ROKU_DEV_PASSWORD" -F mysubmit=Screenshot -F archive= -F passwd="$ROKU_DEV_PASSWORD" \
     http://$ROKU_DEV_TARGET/plugin_inspect >/dev/null
curl --digest -u "rokudev:$ROKU_DEV_PASSWORD" http://$ROKU_DEV_TARGET/pkgs/dev.jpg -o shot.jpg

# debug console (print output): attach AFTER launching, since a channel
# replace drops the connection. Use -d when backgrounding it: without it nc
# exits as soon as its stdin closes, which looks like "no output".
nc -d $ROKU_DEV_TARGET 8085
```

**ECP names OK `Select`** (`/keypress/OK` answers 400) and types with
`/keypress/Lit_<url-encoded char>`; a keyboard dialog keeps what was typed
before, and `/keypress/Backspace` clears it.

**ECP names the Options key `Info`.** `POST /keypress/Options` returns 200 and
does nothing, which looks exactly like the app ignoring the key. Use
`/keypress/Info` when driving the OSD remotely.

**ECP keypress drives the UI**, but presses sent back-to-back are coalesced:
pace them ~0.5s apart or only the first one or two land. Also useful:
`POST /launch/dev?contentId=...&mediaType=...` (deep links), `/query/active-app`,
`/query/device-info`.

- Don't test sign-out on the dev box: it strands the device at a login screen
  someone has to type into. To reach the sign-in screen safely, use Settings ->
  Servers -> Add Server, which opens the same screen with Back as an escape.
- To verify something that normally needs a button press, drive it from an
  instrumented `#if DEBUG` build and read the result on port 8085.
- Screenshots miss anything shorter than ~2s (the capture round-trip is slower).
  A 3s toast will usually not be caught. Use console prints.

Check what the dev Roku actually is before testing: this one is on Wi-Fi, runs
Roku OS 16 (since December 2026; it opens the remote-control socket) and reports a 1080p SDR
display (`GetDisplayProperties`: no HDR10/HLG/DV), so every 4K file re-encodes
there for resolution (`VideoResolutionNotSupported`). To see an HEVC remux on
it, use a 1080p HEVC file with DTS/TrueHD audio. Its captions setting also
burns a subtitle into most deep-linked plays. `ECP /launch/dev?contentId=`
cold-starts the channel, so playback races the bandwidth probe and starts at
the unmeasured default; `POST /input?contentId=` deep-links into the running
channel instead. Port 8085 replays recent history on connect, so mark the log's
line count before acting on new output.

Playback is best verified server-side via Jellyfin `/Sessions` (`NowPlayingItem`,
`PositionTicks`, `PlayMethod`). The screenshot API cannot see the video plane,
so a "black" screenshot during playback is expected, not a bug.

## Debug builds

`manifest` carries `bs_const=DEBUG=false`. Flip to `true`, wrap prints in
`#if DEBUG` / `#end if`, and **always restore it to false** before committing.
Never log item titles, tokens, or server URLs outside a DEBUG guard — the
library is the user's personal media.

## Platform traps that have bitten this codebase

**Files played as they are (direct play), measured on the dev Roku, OS 16.**
- An mkv must have `streamFormat = "mkv"`: opened as `mp4` it fails with -5.
- An mkv starts slowly. Roku reads the file's whole index (Cues) before the
  first frame, about 45 s per MB of it: 2 s to over 60 s, a median near 9 s,
  against a few seconds for the server's HLS copy of the same streams. So an
  mkv is sent as it is only for Always Play Original, and for DTS where the
  output takes it (`DeviceProfile.build`, `PlexPlayback.wantsCopy`).
- Plex copies H.264 into HLS but re-encodes HEVC, so an HEVC mkv there still
  plays as the file. Adding HEVC to its HLS target didn't help: the stream
  never started. Plex also won't direct-play a file whose picked audio track
  isn't the first; it remuxes that one itself.
- In an mkv, `audioTrack` is the track number: the stream's place in the file,
  from 1. Without it Roku goes by its own language setting, not the file's
  default. Jellyfin numbers files beside the mkv first (one .srt shifts every
  stream by one), so use `PlaybackAsk.placeInFile`, not `Index`.
- An mp4, m4v or mov has no track list. Roku ignores `audioTrack` and the
  file's default and plays the best codec in it, so a file with several audio
  tracks is always remuxed (`StreamQuality.mp4TrackUnsure`).
- With captions on, Roku draws an mkv's text subtitles itself.
  `suppressCaptions` stops that.

**`scaleToFit` centers the image inside its region.** Decorations anchored to
the region's edges (fade masks, gradients) therefore miss the image's real edge
and produce a hard seam. Fix: observe `loadStatus = "ready"` and read
`bitmapWidth`/`bitmapHeight` to find the actual fitted size, then position
relative to that. This caused three separate visual bugs (hero seam, backdrop
edges, detail thumbnails) before it was understood as one root cause.

**A one-row MarkupGrid is a horizontal strip.** With `numRows = 1` it ignores
Up/Down and scrolls Left/Right through every item, so "jump N items on Down"
logic written for a multi-row grid does nothing. Screens that use a one-row
grid (the Spotlight list pages' poster strip) must route Up/Down themselves.

**RowList / MarkupGrid recycle their item components.** Every branch of an
item's content handler must reset *every* field it might set — a missing `else`
leaves the previous item's artwork, opacity or scale on screen. If you write
`if x <> "" then node.uri = x`, you need the `else node.uri = ""`.

**Task fields coalesce same-tick writes.** Two requests assigned to a Task's
`request` field in the same tick means the first is silently lost. Screens that
issue more than one request use a serialized queue — see `enqueue()` /
`pumpQueue()` in `MediaDetailScreen.bs` and `PlayerScreen.bs`. Any screen doing
multiple requests needs the same pattern; direct `m.apiTask.request = …` writes
are only safe when a screen issues exactly one request at a time. Home has the
same thing per task (`send()` / `pump()` / `released()` over `m.q`).

**Inside a namespace, a variable named like one of its functions IS the
function.** bsc resolves the bare name to `Ns_name`, so
`PlexAccount.save(token, ...)` wrote the function `plexaccount_token` to the
registry, which stops the task in the debugger and freezes the app.
`tests/shadowing.js` (part of `npm test`) fails on any parameter or local that
shadows a sibling function.

**Focus.** The player uses a *virtual* highlight (`m.zone` / `m.btnIdx` /
`m.menuIdx`) rather than real SceneGraph focus, because real focus produced
invisible-button traps twice. Don't "simplify" it back to real focus.

**One media player instance plays at a time.** A Video node started while
another Audio or Video node is playing fails at once with `errorMsg` "player:
only one playing instance supported" (`state = "error"`, verified on hardware). So the theme song must stop before the player opens a stream, and
the detail-screen hero trailer (`HeroTrailerPlayer`) waits for a theme to end
instead of playing muted under it as the Apple app does. A Video node outside
the focused screen never takes focus as long as nothing calls `setFocus` on it
and `enableUI` is false; it can be re-parented between screens while playing
(the hero trailer's series -> episode hand-off relies on this).

**SceneGraph colours are `#RRGGBBAA` — alpha LAST.** `#40FFFFFF` (Android's
"white at 25%") is opaque cyan here; write `#FFFFFF40`. The player's scrubber
track, "Finishes at" and subtitle lines rendered cyan for months this way.
`tests/colors.js` (part of `npm test`) fails on any 8-digit colour that only
makes sense alpha-first.

**The system dialog font has no box-drawing characters.** A
`StandardMessageDialog` title, message or button draws its text in Roku's own
font, not Inter: Switch Server's "─ More Plex servers ─" heading showed two
empty boxes. Em dashes, bullets and curly quotes render there.
`tests/glyphs.js` (part of `npm test`) fails on any U+2500-U+257F character
in code, literal or `Chr()`.

**A fully opaque Rectangle inside a MaskGroup draws unmasked** (seen on a
low-end Roku: the skip pill's purple fill poked out square past its capsule
at opacity 1.0, and was clipped at 0.99 and 0.55). Keep masked fills below
opacity 1.

**Subtitles are burned in server-side** (`SubtitleStreamIndex` + an Encode
profile). Roku's native HLS-VTT rendering silently fails; burn-in works for
every format (srt/ass/pgs) and QSV makes the re-encode cheap. This means a
subtitle change requires a stream restart, and Roku's own caption UI has no
native track to toggle — the app translates `GetCaptionsMode()` into a track
choice itself (`captionsMode()` / `applyCaptionsMode()` in `PlayerScreen.bs`).

**Seerr's session cookie is handled by hand.** `SeerrTask` reads
`connect.sid` from `GetResponseHeadersArray()` (an AA of headers would keep
one Set-Cookie of several), stores it in registry section `seerr` under a
key per server, and sends it as a `Cookie` header; no cookie store is
enabled, so it never travels with a Jellyfin request. Never print it, the
Plex token or a password. Requests run as the signed-in person (Plex PIN or
a Seerr username), never with an admin API key.

**Jellyfin remote control needs Roku OS 16.** The dashboard's Stop and
Message arrive only over Jellyfin's `/socket` WebSocket (12.x has no polling
route), and remote viewers reach the server over https, so a client has to do
TLS -- which rules out a hand-rolled WebSocket on `roStreamSocket` (plain TCP).
`roWebSocket` (OS 16.0) does TLS, framing, masking and ping/pong natively.
On 15.x `CreateObject("roWebSocket")` still returns an object, but every
`Open()` fails with error 29 "WebSockets are not allowed", so
`RemoteControlTask` gates on `GetOSVersion().major >= 16` and does nothing on
older firmware. `Open()` with no wait returns false even when it will
succeed; the Opened/Closed/Error events decide. bsc 0.73.7 doesn't know the
component, hence the `bs:disable-next-line: 1129`. The dev Roku is on
16.x, so the socket can be tested there end to end.

**No playback speed.** Roku's Video node reference documents no rate field.
The `playbackSpeed` field apps use is undocumented: it is ignored on some
devices (e.g. a 3600X on 15.3.4), stops at 2x on others, drifts or desyncs on
surround passthrough, and Roku turned it off once in 2024 before restoring it
with no support promise. Its support depends on the device and stream, not on
the OS version, so an OS gate can't make a Speed menu honest. Not built; if it
ever is, it has to measure the rate on the device before offering it (see
jellyrock issue 1316 and jellyfin-roku PR 690).

## Certification

Public release is gated on Roku's certification criteria. Ones that have already
forced code changes:

- **3.2** home rendered within 15s; `AppLaunchComplete` beacon required. Roku
  defers the beacon to the next render pass, so signalling it early is safe —
  but never move it somewhere it might *not* fire (e.g. behind a successful
  library load), because a missing beacon is an automatic fail.
- **3.7** package under 4 MB.
- **4.4** the Options (`*`) key is reserved for Roku during playback. The app
  must never consume it, in any OSD zone.
- **4.7** trick-play thumbnails for content over 15 minutes. Jellyfin serves
  **no BIF**, so `HDBifUrl` is unusable — this needs a custom overlay drawing
  Jellyfin's JPEG tile sheets.
- **4.8** honour the Roku global caption settings.
- **4.10** bookmarks for content over 15 minutes, kept 30 days.
- **5.1 / 5.2** deep linking and Direct to Play. All `mediaType` values must
  begin playback immediately *except* `season`, which may show a springboard.
  `series` must resolve a "smart bookmark" (next unwatched episode). An invalid
  `contentId` must show an error and land on the home screen.

## Jellyfin server

Develop against Jellyfin 10.11.x with hardware transcoding (QSV). Trickplay tile
sheets are 6x6 at 320x180, which makes **1920x1080** per sheet. Do not raise the
tile count: 3200x1800 sheets exceed the 2048x2048 max texture size on older
Roku models.

Read trickplay geometry from the item's own `Trickplay` metadata rather than
assuming. The player takes the widest resolution whose sheet fits 2048x2048
(`PlayerSession.trickplayPick`) and scrubs on the timestamp alone when none
does, so a server left on Jellyfin's 10x10 default shows no frames. It carries `Width`, `Height`, `TileWidth`, `TileHeight`,
`ThumbnailCount` and `Interval` per item.

## Fix what you find

If you come across a problem while working (a missing test, a red or flaky CI job, a
bug, dead code, a broken workflow), fix it as part of the work. Don't just mention
it in a summary and move on. If the fix doesn't belong in the current PR, open a
follow-up issue and do it next. Only hand something back when it truly needs the
user: credentials, a paid account, a product decision, or physical hardware. Say
exactly what's needed.

## Conventions

- Comments explain **why**, especially where the code looks odd — most of the
  odd-looking code here is working around a platform trap listed above. Match
  the surrounding density; don't narrate what the code already says.
- Branch -> PR -> merge on green CI. Tag push is the real ship gate: it builds the GitHub Release zip, and a signer on the owner's network (outside this repo) picks that release up, re-keys an idle Roku, signs the zip and sends the `.pkg` to the owner, who uploads it to the Roku developer portal by hand (Roku has no public upload API). `scripts/package-signed.sh` is the manual fallback.
- Keep old API routes/behaviour working for already-deployed clients.
