// Runs the off-device BrightScript tests: `npm test` transpiles the project
// (bsc) and this executes each tests/*Tests.brs against the transpiled module
// it covers, using the @rokucommunity/brs interpreter. Only pure logic is
// testable this way -- what touches SceneGraph nodes, the registry or the
// network is tests/rig/'s (rig/run.js), or needs a real device.
const { spawnSync } = require('child_process');
const path = require('path');
const fs = require('fs');
const os = require('os');

const root = path.resolve(__dirname, '..');
const brs = path.join(root, 'node_modules', '.bin', 'brs');

// test file -> the transpiled module(s) it needs
const suites = {
    'StreamQualityTests.brs': ['out/source/utils/StreamQuality.brs'],
    'PlaybackAskTests.brs': ['out/source/utils/StreamQuality.brs', 'out/source/utils/PlaybackAsk.brs'],
    'ConfirmTests.brs': ['out/source/utils/Confirm.brs'],
    'NextEpisodeTests.brs': ['out/source/utils/NextEpisode.brs'],
    'ContinueWatchingTests.brs': ['out/source/utils/UrlEncode.brs', 'out/source/utils/ContinueWatching.brs'],
    'HeroTrailerTests.brs': ['out/source/utils/HeroTrailer.brs'],
    'ShowStatusTests.brs': ['out/source/utils/ShowStatus.brs'],
    'SeriesMetaTests.brs': ['out/source/utils/SeriesMeta.brs'],
    'ImageUrlTests.brs': ['out/source/utils/StreamQuality.brs', 'out/source/utils/ImageUrl.brs'],
    'RowWindowTests.brs': ['out/source/utils/RowWindow.brs'],
    'PlexTvTests.brs': ['out/source/utils/Seerr.brs', 'out/source/utils/PlexTv.brs'],
    'CapsTests.brs': ['out/source/utils/ServerKind.brs', 'out/source/utils/Caps.brs', 'out/source/utils/Theme.brs'],
    'PlexMapTests.brs': ['out/source/utils/UrlEncode.brs', 'out/source/utils/PlexMap.brs', 'out/source/utils/ContinueWatching.brs'],
    'PlexImagesTests.brs': ['out/source/utils/PlexMap.brs', 'out/source/utils/StreamQuality.brs', 'out/source/utils/ImageUrl.brs'],
    'PlexApiTests.brs': ['out/components/tasks/PlexApi.brs'],
    'PlexPlaybackTests.brs': ['out/source/utils/PlexMap.brs', 'out/source/utils/StreamQuality.brs', 'out/source/utils/PlayingQuality.brs', 'out/source/utils/PlexPlayback.brs'],
    'SkipPillTests.brs': ['out/source/utils/SkipPill.brs'],
    'PlayingQualityTests.brs': ['out/source/utils/PlayingQuality.brs'],
    'StreamLineTests.brs': ['out/source/utils/StreamLine.brs'],
    'AdminDashTests.brs': ['out/source/utils/AdminDash.brs', 'out/source/utils/Caps.brs', 'out/source/utils/Theme.brs'],
    'RemoteControlTests.brs': ['out/source/utils/RemoteControl.brs'],
    'RatingChipTests.brs': ['out/source/utils/RatingChip.brs'],
    'ExifTests.brs': ['out/source/utils/Exif.brs'],
    'WatchStateTests.brs': ['out/source/utils/UrlEncode.brs', 'out/source/utils/WatchState.brs'],
    'RailItemsTests.brs': ['out/source/utils/RailItems.brs'],
    'DetailActionsTests.brs': ['out/source/utils/UrlEncode.brs', 'out/source/utils/DetailActions.brs'],
    'FileInfoTests.brs': ['out/source/utils/LanguagePrefs.brs', 'out/source/utils/FileInfo.brs'],
    'SeasonPageTests.brs': ['out/source/utils/SeasonPage.brs'],
    'DetailNavTests.brs': ['out/source/utils/DetailNav.brs'],
    'DetailLayoutTests.brs': ['out/source/utils/DetailLayout.brs'],
    'FadesTests.brs': ['out/source/utils/Fades.brs'],
    'LanguagePrefsTests.brs': ['out/source/utils/LanguagePrefs.brs'],
    'SharedListsTests.brs': ['out/source/utils/SharedLists.brs'],
    'ListsModelTests.brs': ['out/source/utils/UrlEncode.brs', 'out/source/utils/SharedLists.brs', 'out/source/utils/RailItems.brs', 'out/source/utils/ListsModel.brs'],
    'SeerrTests.brs': ['out/source/utils/Seerr.brs', 'out/source/utils/SeerrSeasons.brs'],
    'SeerrSeasonsTests.brs': ['out/source/utils/Seerr.brs', 'out/source/utils/SeerrSeasons.brs'],
    'ListLayoutTests.brs': ['out/source/utils/ListLayout.brs'],
    'EntitiesTests.brs': ['out/source/utils/Entities.brs'],
    'PlayerSessionTests.brs': ['out/source/utils/PlayerSession.brs'],
    'WatchlistTests.brs': ['out/source/utils/UrlEncode.brs', 'out/source/utils/Seerr.brs', 'out/source/utils/SeerrSeasons.brs', 'out/source/utils/Watchlist.brs'],
    'SettingsSyncTests.brs': ['out/source/utils/UrlEncode.brs', 'out/source/utils/RailItems.brs', 'out/source/utils/SettingsSync.brs'],
    'WrappedTests.brs': ['out/source/utils/Wrapped.brs'],
    'PlexSearchTests.brs': ['out/source/utils/Quality.brs', 'out/source/utils/Filmography.brs', 'out/source/utils/PlexSearch.brs'],
    'TrackMemoryTests.brs': ['out/source/utils/LanguagePrefs.brs', 'out/source/utils/TrackMemory.brs'],
    'SearchServersTests.brs': ['out/source/utils/ServerKind.brs', 'out/source/utils/Quality.brs', 'out/source/utils/Filmography.brs', 'out/source/utils/SearchServers.brs'],
    'PlainHttpTests.brs': ['out/source/utils/StreamQuality.brs', 'out/source/utils/Confirm.brs', 'out/source/utils/PlainHttp.brs'],
    'ServerPluginsTests.brs': ['out/source/utils/ServerPlugins.brs'],
    'LicensesTests.brs': ['out/source/utils/Licenses.brs'],
    'ServerSwitchTests.brs': ['out/source/utils/ServerKind.brs', 'out/source/utils/PlexTv.brs', 'out/source/utils/ServerSwitch.brs'],
    'LibraryViewTests.brs': ['out/source/utils/LibraryView.brs'],
    'HomeLoadTests.brs': ['out/source/utils/RailItems.brs', 'out/source/utils/HomeLoad.brs', 'out/source/utils/Quality.brs'],
    'I18nTests.brs': ['out/source/utils/I18n.brs'],
    'CountsTests.brs': ['UrlEncode', 'SharedLists', 'RailItems', 'ListsModel', 'Seerr', 'SeerrSeasons', 'Watchlist', 'ChannelManagement', 'AdminDash', 'Theme', 'ServerKind', 'Quality', 'Filmography', 'SearchServers', 'ServerPlugins'].map((m) => `out/source/utils/${m}.brs`),
    'MeasureTests.brs': ['out/source/utils/Measure.brs'],
    'TaskGuardTests.brs': ['out/source/utils/TaskGuard.brs'],
    'ScreenTasksTests.brs': ['out/source/utils/ScreenTasks.brs'],
    'RedactTests.brs': ['out/source/utils/Redact.brs'],
    'GuideWindowTests.brs': ['out/source/utils/GuideWindow.brs'],
    'ServerClockTests.brs': ['out/source/utils/ServerClock.brs'],
    'ServersTests.brs': ['out/source/utils/ServerKind.brs', 'out/source/utils/Servers.brs'],
    'ViewModeTests.brs': ['out/source/utils/ViewMode.brs'],
    'SignInErrorTests.brs': ['out/source/utils/SignInError.brs'],
    'YouTubeTests.brs': ['out/source/utils/YouTube.brs', 'out/source/utils/Quality.brs'],
    'RemindersTests.brs': ['out/source/utils/Reminders.brs'],
    'ChannelManagementTests.brs': ['out/source/utils/ChannelManagement.brs'],
    'DeviceProfileTests.brs': ['out/source/utils/StreamQuality.brs', 'out/source/utils/DeviceProfile.brs'],
    'UrlEncodeTests.brs': ['out/source/utils/UrlEncode.brs', 'out/source/utils/SharedLists.brs', 'out/source/utils/RailItems.brs', 'out/source/utils/ListsModel.brs', 'out/source/utils/SettingsSync.brs', 'out/source/utils/Seerr.brs', 'out/source/utils/SeerrSeasons.brs', 'out/source/utils/Watchlist.brs'],
    'HttpTests.brs': ['out/source/utils/Redact.brs', 'out/source/utils/Http.brs']
};

// Every module may format its text with I18n (templates, dates), so every
// suite loads it.
const I18N = 'out/source/utils/I18n.brs';
for (const modules of Object.values(suites)) {
    if (!modules.includes(I18N)) modules.unshift(I18N);
}

// Suites that read the package: the staged folders they need under pkg:/.
const readsPackage = {
    'LicensesTests.brs': ['licenses'],
    'I18nTests.brs': ['locale'],
    'CountsTests.brs': ['locale'],
};

// Suites run once per device locale (brs's tr() reads the staged
// locale/<LOCALE>/translations.ts; it knows only Roku's documented ids, so
// es_MX, fr_FR and ja_JP can't be read there).
const perLocale = {
    'I18nTests.brs': ['en_US', 'de_DE', 'es_ES', 'fr_CA', 'pt_BR'],
    'CountsTests.brs': ['en_US', 'de_DE', 'es_ES', 'fr_CA', 'pt_BR'],
};

// SASHIMI_TEST_MODULE swaps in another build of the module under test, to
// check that the tests fail against code they are meant to catch. With more
// than one suite, SASHIMI_TEST_SUITE (a test file name) picks which one runs.
// A suite that loads several modules swaps only the one with the same file
// name (a mutant SettingsSync.brs still runs beside the real RailItems.brs).
const override = process.env.SASHIMI_TEST_MODULE;
const only = process.env.SASHIMI_TEST_SUITE;
if (only && !suites[only]) {
    console.error(`unknown suite ${only}`);
    process.exit(1);
}

let failed = false;
for (const [test, modules] of Object.entries(suites)) {
    if (only && test !== only) continue;
    let files = modules.map((m) => path.join(root, m));
    if (override) {
        const at = modules.length === 1 ? 0 : modules.findIndex((m) => path.basename(m) === path.basename(override));
        if (at < 0) {
            console.error(`${test}: ${path.basename(override)} is none of ${modules.join(', ')}`);
            process.exit(1);
        }
        files[at] = override;
    }
    for (const f of files) {
        if (!fs.existsSync(f)) {
            console.error(`${test}: missing ${f} (run bsc first)`);
            process.exit(1);
        }
    }
    // A suite that reads a bundled file resolves pkg: inside the staged
    // package (bsc's out/), which also proves the package carries it. The
    // root holds only the folders it reads: given out/ itself, brs would also
    // load every XML component and warn about each Task.
    let rootArgs = [];
    let pkgRoot = null;
    if (readsPackage[test]) {
        pkgRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'sashimi-pkg-'));
        for (const d of readsPackage[test]) fs.symlinkSync(path.join(root, 'out', d), path.join(pkgRoot, d));
        rootArgs = ['--root', pkgRoot];
    }
    let output = '';
    let status = 0;
    for (const locale of perLocale[test] || ['']) {
        const env = { ...process.env, LOCALE: locale };
        const run = spawnSync(brs, [...rootArgs, ...files, path.join(__dirname, test)], { encoding: 'utf8', cwd: __dirname, env });
        const out = `${run.stdout || ''}${run.stderr || ''}`;
        // Each run has to finish clean on its own.
        if (run.status !== 0 || !out.includes('ALL PASSED')) status = 1;
        output += out;
    }
    if (pkgRoot) fs.rmSync(pkgRoot, { recursive: true, force: true });
    process.stdout.write(output);
    // The interpreter exits 0 even when a script errors, so the suite must
    // say it finished clean.
    if (status !== 0 || output.includes('FAIL ') || output.includes('Error reading translations')) {
        console.error(`${test}: FAILED`);
        failed = true;
    }
}
process.exit(failed ? 1 : 0);
