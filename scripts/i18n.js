// Rewrites locale/*/translations.ts in one canonical form (sorted, escaped,
// regional copies equal to their language's main file), dropping entries no
// tr() uses any more. To add strings, pass a JSON file of
//   { "English text": { "de": "...", "es": "...", "fr": "...", "pt-BR": "...", "ja": "..." } }
// (the Apple app's language codes):
//   node scripts/i18n.js [new-strings.json ...]
// then `npm test` (tests/i18n.js) says what is still missing.
const fs = require('fs');
const path = require('path');
const os = require('os');
const { execFileSync } = require('child_process');

const root = path.resolve(__dirname, '..');
const localeDir = path.join(root, 'locale');

// main locale -> its language in the JSON, and the regional copies.
const LANGS = {
    de_DE: { code: 'de', copies: [] },
    es_ES: { code: 'es', copies: ['es_MX'] },
    fr_CA: { code: 'fr', copies: ['fr_FR'] },
    ja_JP: { code: 'ja', copies: [] },
    pt_BR: { code: 'pt-BR', copies: [] },
};

const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const unesc = (s) => s.replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(+n)).replace(/&amp;/g, '&');

function read(file) {
    const out = new Map();
    if (!fs.existsSync(file)) return out;
    const src = fs.readFileSync(file, 'utf8');
    for (const m of src.matchAll(/<source>([^<]*)<\/source>\s*<translation>([^<]*)<\/translation>/g)) {
        out.set(unesc(m[1]), unesc(m[2]));
    }
    return out;
}

function write(file, lang, entries) {
    const keys = [...entries.keys()].sort((a, b) => (a < b ? -1 : a > b ? 1 : 0));
    let s = '<?xml version="1.0" encoding="utf-8"?>\n<!DOCTYPE TS>\n';
    s += `<TS version="2.0" language="${lang}" sourcelanguage="en_US">\n<context>\n    <name>default</name>\n`;
    for (const k of keys) {
        s += `    <message>\n        <source>${esc(k)}</source>\n        <translation>${esc(entries.get(k))}</translation>\n    </message>\n`;
    }
    s += '</context>\n</TS>\n';
    fs.mkdirSync(path.dirname(file), { recursive: true });
    fs.writeFileSync(file, s);
}

// Through a file, not a pipe: the lister exits as soon as it has printed, and
// down a pipe that cuts a long list short -- every string past the cut was then
// dropped as unused.
const listDir = fs.mkdtempSync(path.join(os.tmpdir(), 'sashimi-i18n-'));
const listFile = path.join(listDir, 'list');
const fd = fs.openSync(listFile, 'w');
execFileSync('node', [path.join(root, 'tests', 'i18n.js'), '--list'], { stdio: ['ignore', fd, 'inherit'], env: { ...process.env, I18N_CODE_ONLY: '1' } });
fs.closeSync(fd);
const listed = fs.readFileSync(listFile, 'utf8');
fs.rmSync(listDir, { recursive: true, force: true });
const used = new Set(listed.split('\n').filter(Boolean).map((l) => JSON.parse(l.split('\t')[0])));

const added = {};
for (const f of process.argv.slice(2)) Object.assign(added, JSON.parse(fs.readFileSync(f, 'utf8')));

for (const [loc, { code, copies }] of Object.entries(LANGS)) {
    const file = path.join(localeDir, loc, 'translations.ts');
    const entries = read(file);
    for (const [en, tr] of Object.entries(added)) {
        if (tr && typeof tr[code] === 'string' && tr[code] !== '') entries.set(en, tr[code]);
    }
    for (const k of [...entries.keys()]) if (!used.has(k)) entries.delete(k);
    write(file, loc, entries);
    for (const c of copies) {
        fs.mkdirSync(path.join(localeDir, c), { recursive: true });
        fs.copyFileSync(file, path.join(localeDir, c, 'translations.ts'));
    }
    const missing = [...used].filter((k) => !entries.has(k)).length;
    console.log(`${loc}: ${entries.size} entries${missing ? `, ${missing} missing` : ''}`);
}
