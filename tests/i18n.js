// Keeps the app's languages in step with the code. English is the source
// text: every user-visible string goes through tr("English text"), and the
// device's language setting picks locale/<xx_YY>/translations.ts. This fails
// when:
//   - a tr() argument is not a single string literal (then nothing can check
//     that a translation exists for it);
//   - a template made only of placeholders ("%1 %2") lives outside I18n.bs
//     (one key would carry two meanings);
//   - a shipped translations.ts is not well-formed, misses a tr() string,
//     keeps one no code uses, repeats one, leaves one empty, or drops or adds
//     a %n placeholder;
//   - a regional copy (es_MX of es_ES, fr_FR of fr_CA) differs from its
//     language's main file;
//   - English is set straight onto a node: an XML text/title attribute, or
//     `.text = "..."` / `.title = "..."` / `.message = "..."` in code (a
//     SceneGraph attribute is never translated by itself).
// I18N_CODE_ONLY=1 runs only the code checks (while strings are being added).
// `node tests/i18n.js --list` prints every tr() string with where it is used.
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const localeDir = path.join(root, 'locale');

// Every locale folder the package ships, with its translations' language.
// Roku matches the device's locale id exactly (a file under fr_FR is not
// read on an fr_CA device), so each language ships under every id Roku
// reports for it.
const LOCALES = {
    de_DE: 'de_DE',
    es_ES: 'es_ES',
    es_MX: 'es_ES',
    fr_CA: 'fr_CA',
    fr_FR: 'fr_CA',
    ja_JP: 'ja_JP',
    pt_BR: 'pt_BR',
};

// Names that read the same in every language.
const BRANDS = new Set(['Sashimi', 'YouTube', 'Plex', 'Jellyfin', 'Seerr', 'SashimiTV', 'Sashimi Wrapped']);

function walk(dir, out) {
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
        const p = path.join(dir, e.name);
        if (e.isDirectory()) walk(p, out);
        else if (/\.(bs|brs|xml)$/.test(e.name)) out.push(p);
    }
    return out;
}

// The code part of a BrightScript line: string literals kept, the comment
// after an apostrophe (outside a string) or a REM dropped.
function codeOf(line) {
    if (/^\s*rem\b/i.test(line)) return '';
    let inStr = false;
    for (let i = 0; i < line.length; i++) {
        const c = line[i];
        if (c === '"') inStr = !inStr;
        else if (c === "'" && !inStr) return line.slice(0, i);
    }
    return line;
}

const failures = [];
const fail = (msg) => failures.push(msg);
const rel = (f) => path.relative(root, f);

// --- code -----------------------------------------------------------------

const used = new Map(); // source text -> ["file:line", ...]
const files = ['components', 'source'].flatMap((d) => walk(path.join(root, d), []));
const trCall = /(^|[^.\w])tr\s*\(/gi;
const literalArg = /^\s*"((?:[^"\n]|"")*)"\s*\)/;
const setText = /\.(text|title|message|hintText)\s*=\s*"((?:[^"]|"")*)"/gi;

for (const f of files) {
    const lines = fs.readFileSync(f, 'utf8').split('\n');
    if (f.endsWith('.xml')) {
        lines.forEach((line, i) => {
            for (const m of line.matchAll(/\b(text|title|hintText)\s*=\s*"([^"]*)"/g)) {
                const v = m[2].replace(/&amp;/g, '&');
                if (/[A-Za-z]/.test(v) && !BRANDS.has(v)) {
                    fail(`${rel(f)}:${i + 1}: ${m[1]}="${m[2]}" is never translated; set it in code with tr()`);
                }
            }
        });
        continue;
    }
    lines.forEach((raw, i) => {
        const line = codeOf(raw);
        const where = `${rel(f)}:${i + 1}`;
        for (const m of line.matchAll(trCall)) {
            const rest = line.slice(m.index + m[0].length);
            const lit = rest.match(literalArg);
            if (!lit) {
                fail(`${where}: tr() needs one string literal, so its translations can be checked`);
                continue;
            }
            const text = lit[1].replace(/""/g, '"');
            if (text.trim() === '') {
                fail(`${where}: tr("") has nothing to translate`);
                continue;
            }
            if (!/\p{L}/u.test(text.replace(/%\d+/g, '')) && !f.endsWith(path.join('utils', 'I18n.bs'))) {
                fail(`${where}: tr("${text}") is only placeholders; give it words, or add a helper to I18n.bs`);
            }
            if (!used.has(text)) used.set(text, []);
            used.get(text).push(where);
        }
        for (const m of line.matchAll(setText)) {
            const v = m[2];
            if (/[A-Za-z]{2}/.test(v) && !BRANDS.has(v)) {
                fail(`${where}: .${m[1]} = "${v}" is never translated; use tr()`);
            }
        }
    });
}

if (process.argv.includes('--list')) {
    for (const [text, where] of [...used.entries()].sort((a, b) => a[0].localeCompare(b[0]))) {
        console.log(`${JSON.stringify(text)}\t${where.join(' ')}`);
    }
    process.exit(0);
}

// --- translations ----------------------------------------------------------

const ENTITIES = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'" };
function unescapeXml(s, where) {
    return s.replace(/&(#x[0-9A-Fa-f]+|#\d+|\w+);?/g, (all, name) => {
        if (!all.endsWith(';')) {
            fail(`${where}: bare "&" (write &amp;)`);
            return all;
        }
        if (name[0] === '#') {
            return String.fromCodePoint(name[1] === 'x' ? parseInt(name.slice(2), 16) : parseInt(name.slice(1), 10));
        }
        if (!(name in ENTITIES)) {
            fail(`${where}: unknown entity &${name};`);
            return all;
        }
        return ENTITIES[name];
    });
}

// A strict reader for the one shape Roku's TS files take. Anything else --
// an unclosed tag, stray text, a raw "<" -- is reported, not skipped.
function readTs(file) {
    const where = rel(file);
    const src = fs.readFileSync(file, 'utf8');
    if (src.charCodeAt(0) === 0xfeff) fail(`${where}: starts with a byte-order mark`);
    const body = src.replace(/^<\?xml[^>]*\?>\s*/, '').replace(/^<!DOCTYPE TS>\s*/, '');
    if (body === src && !/^<TS/.test(src)) fail(`${where}: no <?xml ...?> declaration`);
    // Tag balance over the whole document.
    const stack = [];
    for (const m of body.matchAll(/<(\/?)([A-Za-z]+)([^<>]*?)(\/?)>|<|>/g)) {
        if (m[0] === '<' || m[0] === '>') {
            fail(`${where}: stray "${m[0]}" (write &lt; / &gt;)`);
            continue;
        }
        if (m[4]) continue;
        if (m[1]) {
            const top = stack.pop();
            if (top !== m[2]) fail(`${where}: </${m[2]}> closes <${top || 'nothing'}>`);
        } else stack.push(m[2]);
    }
    if (stack.length) fail(`${where}: <${stack.join('>, <')}> never closed`);

    const ts = body.match(/^<TS\b([^>]*)>([\s\S]*)<\/TS>\s*$/);
    if (!ts) {
        fail(`${where}: not a <TS> document`);
        return null;
    }
    const lang = (ts[1].match(/\blanguage="([^"]+)"/) || [])[1];
    const entries = new Map();
    const contexts = [...ts[2].matchAll(/<context>([\s\S]*?)<\/context>/g)];
    if (contexts.length !== 1) fail(`${where}: expected one <context>, found ${contexts.length}`);
    const outside = ts[2].replace(/<context>[\s\S]*?<\/context>/g, '').replace(/<defaultcodec>[^<]*<\/defaultcodec>/, '');
    if (outside.trim()) fail(`${where}: text outside <context>: ${outside.trim().slice(0, 60)}`);
    for (const c of contexts) {
        const inner = c[1].replace(/^\s*<name>default<\/name>/, '');
        if (inner === c[1]) fail(`${where}: the context must be named "default"`);
        const rest = inner.replace(/<message>\s*<source>([^<]*)<\/source>\s*<translation>([^<]*)<\/translation>\s*<\/message>/g, (all, s, t) => {
            const source = unescapeXml(s, where);
            const translation = unescapeXml(t, where);
            if (entries.has(source)) fail(`${where}: "${source}" appears twice`);
            entries.set(source, translation);
            return '';
        });
        if (rest.trim()) fail(`${where}: not a <message><source/><translation/></message>: ${rest.trim().slice(0, 80)}`);
    }
    return { lang, entries };
}

const placeholders = (s) => [...s.matchAll(/%\d+/g)].map((m) => m[0]).sort().join(',');

if (!process.env.I18N_CODE_ONLY) {
    const dirs = fs.existsSync(localeDir) ? fs.readdirSync(localeDir).filter((d) => !d.startsWith('.')) : [];
    for (const d of dirs) {
        if (!(d in LOCALES)) fail(`locale/${d}: not a shipped locale (add it to LOCALES in tests/i18n.js)`);
    }
    const read = {};
    for (const [loc, main] of Object.entries(LOCALES)) {
        const file = path.join(localeDir, loc, 'translations.ts');
        if (!fs.existsSync(file)) {
            fail(`locale/${loc}/translations.ts is missing`);
            continue;
        }
        const extra = fs.readdirSync(path.join(localeDir, loc)).filter((n) => n !== 'translations.ts');
        if (extra.length) fail(`locale/${loc}: unexpected ${extra.join(', ')}`);
        const ts = readTs(file);
        if (!ts) continue;
        read[loc] = { ts, raw: fs.readFileSync(file, 'utf8') };
        const where = rel(file);
        if (ts.lang !== main) fail(`${where}: language="${ts.lang}", expected "${main}"`);
        for (const [text, at] of used) {
            if (!ts.entries.has(text)) fail(`${where}: no translation for "${text}" (${at[0]})`);
        }
        for (const [source, translation] of ts.entries) {
            if (!used.has(source)) fail(`${where}: "${source}" is not used by any tr()`);
            if (translation.trim() === '') fail(`${where}: "${source}" has an empty translation`);
            if (placeholders(source) !== placeholders(translation)) {
                fail(`${where}: "${source}" -> "${translation}" changes the placeholders`);
            }
        }
    }
    for (const [loc, main] of Object.entries(LOCALES)) {
        if (loc !== main && read[loc] && read[main] && read[loc].raw !== read[main].raw) {
            fail(`locale/${loc}/translations.ts differs from locale/${main}/translations.ts (copy it)`);
        }
    }
}

if (failures.length) {
    for (const f of failures) console.error(f);
    console.error(`i18n: ${failures.length} problem(s)`);
    process.exit(1);
}
console.log(`i18n: ${used.size} strings, ${Object.keys(LOCALES).length} locales${process.env.I18N_CODE_ONLY ? ' (code only)' : ''}`);
