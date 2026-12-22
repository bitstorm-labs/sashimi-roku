// Runs every suite in this folder on the task-thread harness (roku.js), a few
// at a time: `npm test` does, after bsc has staged the app in out/.
//   node tests/rig/run.js PlexStreamTests   only the suites named
//   SASHIMI_TEST_APP=<dir>                  another staged app, to check that
//                                           a test fails on code it should catch
const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const wanted = process.argv.slice(2);
const suites = fs.readdirSync(__dirname).filter((f) => f.endsWith('Tests.brs'))
    .filter((f) => !wanted.length || wanted.includes(path.basename(f, '.brs')));
if (!suites.length) {
    console.error(`rig: no suite named ${wanted.join(', ')}`);
    process.exit(1);
}

function run(suite) {
    return new Promise((done) => {
        const child = spawn(process.execPath, [path.join(__dirname, 'roku.js'), path.join(__dirname, suite)]);
        let output = '';
        child.stdout.on('data', (d) => { output += d; });
        child.stderr.on('data', (d) => { output += d; });
        child.on('close', (code) => {
            // brs exits 0 on a script error, so a suite has to say it finished
            // clean, and the app may not have hit anything brs complains about.
            const ok = code === 0 && output.includes('ALL PASSED') && !output.includes('FAIL ') && !output.includes('BRIGHTSCRIPT: ERROR');
            process.stdout.write(`${suite}: ${output}`);
            if (!ok) console.error(`${suite}: FAILED`);
            done(ok);
        });
    });
}

(async () => {
    const queue = [...suites];
    const results = [];
    const worker = async () => { while (queue.length) results.push(await run(queue.shift())); };
    await Promise.all(Array.from({ length: Math.min(4, os.cpus().length) }, worker));
    process.exit(results.every(Boolean) ? 0 : 1);
})();
