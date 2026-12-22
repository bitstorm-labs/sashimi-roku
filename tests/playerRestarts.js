// tests/rig/PlayerTests.brs runs PlayerScreen's stream restarts; this covers
// the callers it doesn't drive (channels, Up Next, a new restart added later).
// Two mistakes there were invisible until a viewer hit them, so the shape of
// every one is checked:
// a restart that left the old stream playing (its error or end was then
// handled as the new stream's), and per-item retry flags carried into the
// next item (one bad file transcoded everything after it).
const fs = require('fs');
const path = require('path');

const file = path.join(__dirname, '..', 'components', 'screens', 'player', 'PlayerScreen.bs');
const src = fs.readFileSync(process.env.SASHIMI_PLAYER_SOURCE || file, 'utf8').split(/\r?\n/);

// name -> body lines, comments dropped
const subs = {};
let name = null;
for (const raw of src) {
    const line = raw.replace(/^\s*'.*$/, '').trim();
    const start = /^(?:sub|function)\s+(\w+)\s*\(/i.exec(line);
    if (start) { name = start[1]; subs[name] = []; continue; }
    if (/^end (sub|function)$/i.test(line)) { name = null; continue; }
    if (name && line) subs[name].push(line);
}

const problems = [];
const at = (body, re) => (body || []).findIndex((l) => re.test(l));

// Where a new stream may be asked for without stopping the node: nothing is
// playing in any of these. All others go through restartFrom.
const idle = {
    restartFrom: 'stops it itself',
    onItemDataChanged: 'a fresh item',
    playEpisode: 'the last episode has ended or was stopped',
    onStreamReady: 'the second negotiation, before play',
    onVideoState: 'the node has already failed',
    replayFinished: 'the item has ended',
    tickUpNext: 'a channel break, before the programme',
};
for (const [n, body] of Object.entries(subs)) {
    if (body.some((l) => /\brequestStream\(/.test(l)) && !idle[n]) problems.push(`${n}() asks for a new stream itself; use restartFrom()`);
}

const r = subs.restartFrom;
const order = [at(r, /^m\.pendingStartSecs = /), at(r, /^m\.video\.control = "stop"$/), at(r, /^requestStream\(/)];
if (order.includes(-1) || order[0] > order[1] || order[1] > order[2]) problems.push('restartFrom() must set pendingStartSecs, stop the node, then request');

for (const n of ['init', 'onItemDataChanged', 'playEpisode']) {
    if (at(subs[n], /^resetRetries\(\)$/) === -1) problems.push(`${n}() must call resetRetries()`);
}
for (const f of ['forceTranscode', 'noVideoCopy', 'silentRetry']) {
    if (at(subs.resetRetries, new RegExp(`^m\\.${f} = false`)) === -1) problems.push(`resetRetries() must clear m.${f}`);
}

// Roku drops an audioTrack set before the content it belongs to.
const ready = subs.onStreamReady;
if (!(at(ready, /^m\.video\.audioTrack = /) > at(ready, /^m\.video\.content = /))) problems.push('onStreamReady() must set audioTrack after content');

// An mkv reopened mid-item is a slow start again, not a slow link: what the
// stall watchdog calls started is the stream's flag, cleared with each one.
if (at(ready, /^m\.streamStarted = false$/) === -1) problems.push('onStreamReady() must clear m.streamStarted');
if (at(subs.onVideoState, /^m\.streamStarted = true$/) === -1) problems.push('onVideoState() must set m.streamStarted on playing');
if (at(subs.onBufferTimer, /^started: m\.streamStarted$/) === -1) problems.push('onBufferTimer() must pass m.streamStarted to stallAction');

if (at(ready, /^m\.noCopy = \(r\.noCopy = true\)$/) === -1) problems.push('onStreamReady() must take noCopy off the answer');
if (at(subs.onBufferTimer, /^noCopy: m\.noCopy$/) === -1) problems.push('onBufferTimer() must pass m.noCopy to stallAction');
// Auto's own steps travel as maxBitrate too, so the servers are told apart.
if (at(subs.requestStream, /^req\.qualityPicked = StreamQuality\.viewerPicked\(/) === -1) problems.push('requestStream() must say whether the viewer picked the quality');

if (problems.length) {
    for (const p of problems) console.error('playerRestarts: ' + p);
    process.exit(1);
}
console.log('playerRestarts: ok');
