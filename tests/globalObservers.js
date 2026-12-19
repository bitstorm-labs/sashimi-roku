// A screen that observes m.global must let go when MainScene retires it:
// observers left on m.global keep running a retired screen's handlers (a
// closed detail screen re-reading its item on every watched-state change)
// and keep the screen reachable. Every component under components/screens
// that calls m.global.observeFieldScoped declares a `retired` field and
// unobserves each of those fields (unobserveFieldScoped) in its handler;
// MainScene.retireScreen sets it.
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const dir = path.join(root, 'components', 'screens');

function walk(d) {
    let out = [];
    for (const e of fs.readdirSync(d, { withFileTypes: true })) {
        const p = path.join(d, e.name);
        if (e.isDirectory()) out = out.concat(walk(p));
        else if (e.name.endsWith('.bs')) out.push(p);
    }
    return out;
}

const fields = (src, verb) => new Set([...src.matchAll(new RegExp(`m\\.global\\.${verb}\\("([^"]+)"`, 'g'))].map((m) => m[1]));

let failed = false;
let screens = 0;
for (const file of walk(dir)) {
    const src = fs.readFileSync(file, 'utf8');
    const observed = fields(src, 'observeFieldScoped');
    if (observed.size === 0) continue;
    screens++;
    const rel = path.relative(root, file);
    const xml = file.replace(/\.bs$/, '.xml');
    if (!fs.existsSync(xml) || !/<field\s+id="retired"/.test(fs.readFileSync(xml, 'utf8'))) {
        console.error(`globalObservers: ${rel} observes m.global but its component has no "retired" field`);
        failed = true;
    }
    const released = fields(src, 'unobserveFieldScoped');
    for (const f of observed) {
        if (!released.has(f)) {
            console.error(`globalObservers: ${rel} never unobserves m.global.${f}`);
            failed = true;
        }
    }
}
const scene = fs.readFileSync(path.join(root, 'components', 'MainScene.bs'), 'utf8');
const retire = scene.match(/sub retireScreen\([\s\S]*?end sub/);
if (!retire || !/\.retired = true/.test(retire[0])) {
    console.error('globalObservers: MainScene.retireScreen does not set the screen\'s "retired" field');
    failed = true;
}
if (failed) process.exit(1);
console.log(`globalObservers: ${screens} screens let go of m.global when retired`);
