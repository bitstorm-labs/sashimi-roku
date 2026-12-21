// Every id or enum that JellyfinApi puts into a request path or query goes
// through UrlEncode (or Http.escape): a stray "/", "&" or "#" in a value must
// not change the request. JellyfinApi runs on a task thread with the network,
// so it can't run off-device; this reads the source instead. A string literal
// ending in "/", "=" or "." followed by `+ value` must have that value escaped,
// or be one of the known-safe numbers and helpers below. Part of `npm test`.
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const FILES = [
    'components/tasks/JellyfinApi.bs',
    'components/tasks/SeerrTask.bs',
    'source/utils/DetailActions.bs',
    'source/utils/ListsApi.bs',
];

// What may follow a path or query literal unescaped: the escapers, numbers
// turned to text, the token (hex), the server-chosen image types and the
// stream extension (both fixed strings from this code).
const SAFE = [
    /^UrlEncode\.(component|list)\(/,
    /^Http\.escape\(/,
    /^Http\.token\(\)/,
    /^str\(/,
    // Numbers only: an id that happens to be read with .toStr() is still an
    // id, so only these known counters and sizes may skip the escaper.
    /^(skip|daypartIndex|sizeBytes|request\.index)\.(toStr|ToStr)\(\)/,
    /^LibraryView\.enableImageTypes\(\)/,
    /^StreamQuality\.staticExtension\(/,
    /^ListLayout\.SPOTLIGHT_FIELDS\(\)/,
    // Seerr's ids are numbers, written as digits.
    /^Seerr\.numStr\(/,
];

// String-literal-aware scan: returns [literal, rest-of-line] pairs for each
// literal that ends in "/", "=" or "." and is followed by `+`.
function concatenations(line) {
    const out = [];
    let i = 0;
    while (i < line.length) {
        const c = line[i];
        if (c === "'") break; // comment to end of line
        if (c === '"') {
            let j = i + 1;
            let text = '';
            while (j < line.length) {
                if (line[j] === '"' && line[j + 1] === '"') { text += '"'; j += 2; continue; }
                if (line[j] === '"') break;
                text += line[j];
                j += 1;
            }
            const after = line.slice(j + 1);
            const m = after.match(/^\s*\+\s*(.*)$/);
            if (m && /[/=.]$/.test(text)) out.push([text, m[1]]);
            i = j + 1;
            continue;
        }
        i += 1;
    }
    return out;
}

const failures = [];
for (const file of FILES) {
    const lines = fs.readFileSync(path.join(root, file), 'utf8').split('\n');
    lines.forEach((line, n) => {
        const trimmed = line.trim();
        if (trimmed.startsWith("'") || /^print\b/i.test(trimmed)) return;
        for (const [literal, rest] of concatenations(line)) {
            // "/" + path: joining a server-given relative path, not an id.
            if (literal === '/' && /^path\b/.test(rest)) continue;
            // SeerrTask.apiUrl's own join: its callers build (and escape) path.
            if (literal === '/api/v1/' && /^path\b/.test(rest)) continue;
            if (!SAFE.some((re) => re.test(rest))) {
                failures.push(`${file}:${n + 1}: "${literal}" + ${rest.split(/\s*[+),]/)[0]} is not escaped`);
            }
        }
    });
}

if (failures.length) {
    for (const f of failures) console.error('FAIL ' + f);
    console.error(`apiPaths: ${failures.length} unescaped`);
    process.exit(1);
}
console.log('apiPaths: every id in a request path is escaped');
