// Runs the off-device BrightScript tests: `npm test` transpiles the project
// (bsc) and this executes each tests/*Tests.brs against the transpiled module
// it covers, using the @rokucommunity/brs interpreter. Only pure logic is
// testable this way -- anything touching SceneGraph nodes, the registry or the
// network still needs a real device.
const { spawnSync } = require('child_process');
const path = require('path');
const fs = require('fs');
const os = require('os');

const root = path.resolve(__dirname, '..');
const brs = path.join(root, 'node_modules', '.bin', 'brs');

// test file -> the transpiled module(s) it needs
const suites = {
    'StreamQualityTests.brs': ['out/source/utils/StreamQuality.brs'],
    'ConfirmTests.brs': ['out/source/utils/Confirm.brs'],
    'NextEpisodeTests.brs': ['out/source/utils/NextEpisode.brs'],
    'ContinueWatchingTests.brs': ['out/source/utils/ContinueWatching.brs'],
    'HeroTrailerTests.brs': ['out/source/utils/HeroTrailer.brs'],
    'ShowStatusTests.brs': ['out/source/utils/ShowStatus.brs'],
    'SeriesMetaTests.brs': ['out/source/utils/SeriesMeta.brs'],
    'ImageUrlTests.brs': ['out/source/utils/ImageUrl.brs'],
    'RowWindowTests.brs': ['out/source/utils/RowWindow.brs'],
    'PlexTvTests.brs': ['out/source/utils/Seerr.brs', 'out/source/utils/PlexTv.brs'],
    'CapsTests.brs': ['out/source/utils/ServerKind.brs', 'out/source/utils/Caps.brs', 'out/source/utils/Theme.brs'],
    'PlexMapTests.brs': ['out/source/utils/PlexMap.brs', 'out/source/utils/ContinueWatching.brs'],
    'PlexImagesTests.brs': ['out/source/utils/PlexMap.brs', 'out/source/utils/ImageUrl.brs'],
    'PlexApiTests.brs': ['out/components/tasks/PlexApi.brs'],
    'PlexPlaybackTests.brs': ['out/source/utils/PlexMap.brs', 'out/source/utils/PlexPlayback.brs'],
    'SkipPillTests.brs': ['out/source/utils/SkipPill.brs'],
    'StreamLineTests.brs': ['out/source/utils/StreamLine.brs'],
    'AdminDashTests.brs': ['out/source/utils/AdminDash.brs', 'out/source/utils/Caps.brs', 'out/source/utils/Theme.brs'],
    'RemoteControlTests.brs': ['out/source/utils/RemoteControl.brs'],
    'WatchStateTests.brs': ['out/source/utils/WatchState.brs'],
    'RailItemsTests.brs': ['out/source/utils/RailItems.brs'],
    'DetailActionsTests.brs': ['out/source/utils/DetailActions.brs'],
    'FileInfoTests.brs': ['out/source/utils/LanguagePrefs.brs', 'out/source/utils/FileInfo.brs'],
    'SeasonPageTests.brs': ['out/source/utils/SeasonPage.brs'],
    'DetailNavTests.brs': ['out/source/utils/DetailNav.brs'],
    'DetailLayoutTests.brs': ['out/source/utils/DetailLayout.brs'],
    'FadesTests.brs': ['out/source/utils/Fades.brs'],
    'LanguagePrefsTests.brs': ['out/source/utils/LanguagePrefs.brs'],
    'SharedListsTests.brs': ['out/source/utils/SharedLists.brs'],
    'ListsModelTests.brs': ['out/source/utils/SharedLists.brs', 'out/source/utils/ListsModel.brs'],
    'SeerrTests.brs': ['out/source/utils/Seerr.brs', 'out/source/utils/SeerrSeasons.brs'],
    'SeerrSeasonsTests.brs': ['out/source/utils/Seerr.brs', 'out/source/utils/SeerrSeasons.brs'],
    'ListLayoutTests.brs': ['out/source/utils/ListLayout.brs'],
    'EntitiesTests.brs': ['out/source/utils/Entities.brs'],
    'PlayerSessionTests.brs': ['out/source/utils/PlayerSession.brs'],
    'WatchlistTests.brs': ['out/source/utils/Seerr.brs', 'out/source/utils/SeerrSeasons.brs', 'out/source/utils/StreamQuality.brs', 'out/source/utils/Watchlist.brs'],
    'SettingsSyncTests.brs': ['out/source/utils/RailItems.brs', 'out/source/utils/SettingsSync.brs'],
    'WrappedTests.brs': ['out/source/utils/Wrapped.brs'],
    'PlexSearchTests.brs': ['out/source/utils/Quality.brs', 'out/source/utils/Filmography.brs', 'out/source/utils/PlexSearch.brs'],
    'TrackMemoryTests.brs': ['out/source/utils/LanguagePrefs.brs', 'out/source/utils/TrackMemory.brs'],
    'SearchServersTests.brs': ['out/source/utils/ServerKind.brs', 'out/source/utils/Quality.brs', 'out/source/utils/Filmography.brs', 'out/source/utils/SearchServers.brs'],
    'PlainHttpTests.brs': ['out/source/utils/StreamQuality.brs', 'out/source/utils/Confirm.brs', 'out/source/utils/PlainHttp.brs'],
    'ServerPluginsTests.brs': ['out/source/utils/ServerPlugins.brs'],
    'LicensesTests.brs': ['out/source/utils/Licenses.brs'],
    'ServerSwitchTests.brs': ['out/source/utils/ServerKind.brs', 'out/source/utils/PlexTv.brs', 'out/source/utils/ServerSwitch.brs'],
    'LibraryViewTests.brs': ['out/source/utils/LibraryView.brs'],
    'HomeLoadTests.brs': ['out/source/utils/RailItems.brs', 'out/source/utils/HomeLoad.brs', 'out/source/utils/Quality.brs']
};

// Suites that ReadAsciiFile a pkg: path.
const readsPackage = new Set(['LicensesTests.brs']);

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
    // root holds only out/licenses: given out/ itself, brs would also load
    // every XML component and warn about each Task.
    let rootArgs = [];
    let pkgRoot = null;
    if (readsPackage.has(test)) {
        pkgRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'sashimi-pkg-'));
        fs.symlinkSync(path.join(root, 'out', 'licenses'), path.join(pkgRoot, 'licenses'));
        rootArgs = ['--root', pkgRoot];
    }
    const run = spawnSync(brs, [...rootArgs, ...files, path.join(__dirname, test)], { encoding: 'utf8', cwd: __dirname });
    if (pkgRoot) fs.rmSync(pkgRoot, { recursive: true, force: true });
    const output = `${run.stdout || ''}${run.stderr || ''}`;
    process.stdout.write(output);
    // The interpreter exits 0 even when a script errors, so the suite must
    // say it finished clean.
    if (run.status !== 0 || !output.includes('ALL PASSED') || output.includes('FAIL ')) {
        console.error(`${test}: FAILED`);
        failed = true;
    }
}
process.exit(failed ? 1 : 0);
