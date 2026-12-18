// Fails when a parameter or local variable inside a BrighterScript namespace
// has the same name as one of that namespace's own functions. bsc resolves
// such a name to the function (Ns_name), not the variable, so the value
// silently becomes a function reference: PlexAccount.save(token, ...) once
// wrote the function plexaccount_token to the registry and froze the app.
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');

function walk(dir, out) {
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
        const p = path.join(dir, e.name);
        if (e.isDirectory()) walk(p, out);
        else if (e.name.endsWith('.bs')) out.push(p);
    }
    return out;
}

// Strips a line's comment (' or rem) outside string literals.
function code(line) {
    let inStr = false;
    for (let i = 0; i < line.length; i++) {
        const c = line[i];
        if (c === '"') inStr = !inStr;
        else if (!inStr && c === "'") return line.slice(0, i);
    }
    return line;
}

const fnStart = /^\s*(?:public\s+|private\s+)?(?:function|sub)\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(([^)]*)\)/i;
const fnEnd = /^\s*end\s+(?:function|sub)\b/i;
const nsStart = /^\s*namespace\s+([A-Za-z_][A-Za-z0-9_.]*)/i;
const nsEnd = /^\s*end\s+namespace\b/i;
const assign = /^\s*([A-Za-z_][A-Za-z0-9_]*)\s*(?:=|\+=|-=|\*=|\/=)(?!=)/;
const forEach = /^\s*for\s+each\s+([A-Za-z_][A-Za-z0-9_]*)\s+in\b/i;
const forTo = /^\s*for\s+([A-Za-z_][A-Za-z0-9_]*)\s*=/i;

function check(file) {
    const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/).map(code);
    const problems = [];
    let ns = null;
    let nsLines = [];
    const flush = () => {
        if (!ns) return;
        const names = new Set();
        for (const { text } of nsLines) {
            const m = fnStart.exec(text);
            if (m) names.add(m[1].toLowerCase());
        }
        let current = null;
        for (const { text, no } of nsLines) {
            const m = fnStart.exec(text);
            if (m) {
                current = m[1];
                for (const raw of m[2].split(',')) {
                    const p = raw.trim().split(/\s|=/)[0];
                    if (p && names.has(p.toLowerCase())) problems.push(`${no}: ${ns}.${current} parameter "${p}" is also ${ns}.${p}()`);
                }
                continue;
            }
            if (fnEnd.test(text)) { current = null; continue; }
            if (!current) continue;
            for (const re of [assign, forEach, forTo]) {
                const a = re.exec(text);
                if (a && names.has(a[1].toLowerCase())) problems.push(`${no}: ${ns}.${current} local "${a[1]}" is also ${ns}.${a[1]}()`);
            }
        }
    };
    lines.forEach((text, i) => {
        if (nsStart.test(text)) { ns = nsStart.exec(text)[1]; nsLines = []; return; }
        if (nsEnd.test(text)) { flush(); ns = null; return; }
        if (ns) nsLines.push({ text, no: i + 1 });
    });
    return problems.map((p) => `${path.relative(root, file)}:${p}`);
}

const files = process.argv.length > 2 ? process.argv.slice(2) : ['source', 'components'].flatMap((d) => walk(path.join(root, d), []));
const all = files.flatMap(check);
if (all.length) {
    console.log('Namespace names shadowed by variables (bsc compiles them as the function):');
    for (const p of all) console.log('  ' + p);
    console.log('FAILED');
    process.exit(1);
}
console.log('shadowing: ALL PASSED');
