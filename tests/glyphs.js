// Flags box-drawing characters (U+2500-U+257F) in app code. Roku's system
// dialog font (StandardMessageDialog titles, messages and buttons) has none of
// them: Switch Server's "─ More Plex servers ─" heading drew as two empty
// boxes on a device. Caught both as literal characters and as Chr(9472..9599),
// the way this codebase writes non-ASCII. Comments are skipped. Runs from
// `npm test`.
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const dirs = ['components', 'source'];
const FIRST = 0x2500;
const LAST = 0x257f;

function walk(dir, out) {
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
        const p = path.join(dir, e.name);
        if (e.isDirectory()) walk(p, out);
        else if (/\.(bs|brs|xml)$/.test(e.name)) out.push(p);
    }
    return out;
}

// The offending code points on one line of code, [] when none. A BrightScript
// line is cut at its comment quote (a ' outside a string literal); an XML
// comment line is skipped whole.
function boxDrawing(line) {
    const trimmed = line.trim();
    if (trimmed.startsWith('<!--')) return [];
    let code = '';
    let inString = false;
    for (const ch of line) {
        if (ch === '"') inString = !inString;
        if (ch === "'" && !inString) break;
        code += ch;
    }
    if (/^rem\b/i.test(code.trim())) return [];
    const found = [];
    for (const ch of code) {
        const cp = ch.codePointAt(0);
        if (cp >= FIRST && cp <= LAST) found.push(cp);
    }
    for (const m of code.matchAll(/\bChr\(\s*(\d+)\s*\)/gi)) {
        const cp = Number(m[1]);
        if (cp >= FIRST && cp <= LAST) found.push(cp);
    }
    return found;
}

const selfTest = [
    ['return Chr(9472) + " More " + Chr(9472)', 2],
    ['label = "─ More ─"', 2],
    ['buttons.push("│ x")', 1],
    ['return Chr(8212) + " More Plex servers " + Chr(8212)', 0],
    ["x = 1 ' a comment may say Chr(9472) or ─", 0],
    ["' Chr(9472) in a comment", 0],
    ['<!-- ── section ── -->', 0],
    ['s = "it\'s" + Chr(9472)', 1],
    ['return Chr(9675)', 0],
];
let failed = false;
for (const [line, want] of selfTest) {
    const got = boxDrawing(line).length;
    if (got !== want) {
        console.error(`glyphs.js self-test: ${JSON.stringify(line)} found ${got}, expected ${want}`);
        failed = true;
    }
}

const files = process.argv.length > 2 ? process.argv.slice(2) : dirs.flatMap((d) => walk(path.join(root, d), []));
for (const f of files) {
    fs.readFileSync(f, 'utf8').split('\n').forEach((line, i) => {
        for (const cp of boxDrawing(line)) {
            console.error(`${path.relative(root, f)}:${i + 1}: box-drawing U+${cp.toString(16).toUpperCase()} in UI text; Roku's dialog font has none (use an em dash, Chr(8212))`);
            failed = true;
        }
    });
}

if (failed) process.exit(1);
console.log('glyphs: no box-drawing characters in UI text');
