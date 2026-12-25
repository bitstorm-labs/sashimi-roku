// A Rectangle inside a MaskGroup has to stay just under opaque. On the 9100X
// (Roku OS 16) a fully opaque one is drawn UNMASKED: square grey corners
// behind rounded posters, a square behind every cast circle, a square 4K chip.
// So each one in the XML needs an opacity below 1. The colour's own alpha isn't
// enough, because code swaps colours (the 4K chip is opaque, the HD one isn't).
// Runs from `npm test`.
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');

// Line numbers of the Rectangles in `xml` that a MaskGroup would not clip.
function unmasked(xml) {
    const text = xml.replace(/<!--[\s\S]*?-->/g, (c) => c.replace(/[^\n]/g, ' '));
    const bad = [];
    for (const group of text.matchAll(/<MaskGroup\b[\s\S]*?<\/MaskGroup>/g)) {
        for (const rect of group[0].matchAll(/<Rectangle\b[^>]*>/g)) {
            const opacity = /\bopacity\s*=\s*"([^"]*)"/.exec(rect[0]);
            if (opacity && parseFloat(opacity[1]) < 1) continue;
            bad.push(text.slice(0, group.index + rect.index).split('\n').length);
        }
    }
    return bad;
}

const selfTest = [
    ['<MaskGroup><Rectangle color="#1F1F1F" /></MaskGroup>', 1],
    ['<MaskGroup><Rectangle color="#1F1F1F" opacity="1.0" /></MaskGroup>', 1],
    ['<MaskGroup><Group>\n<Rectangle color="#0A0A10C8" />\n</Group></MaskGroup>', 1],
    ['<MaskGroup><Rectangle color="#1F1F1F" opacity="0.99" /></MaskGroup>', 0],
    ['<MaskGroup><Poster /></MaskGroup><Rectangle color="#1F1F1F" />', 0],
    ['<!-- <MaskGroup><Rectangle /></MaskGroup> -->', 0],
];
let failed = false;
for (const [xml, want] of selfTest) {
    if (unmasked(xml).length !== want) {
        console.error(`masks.js self-test: wrong answer for ${xml}`);
        failed = true;
    }
}

function walk(dir, out) {
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
        const p = path.join(dir, e.name);
        if (e.isDirectory()) walk(p, out);
        else if (e.name.endsWith('.xml')) out.push(p);
    }
    return out;
}

for (const f of walk(path.join(root, 'components'), [])) {
    for (const line of unmasked(fs.readFileSync(f, 'utf8'))) {
        console.error(`${path.relative(root, f)}:${line}: opaque Rectangle in a MaskGroup, add opacity="0.99"`);
        failed = true;
    }
}
if (failed) process.exit(1);
console.log('masks: every Rectangle in a MaskGroup is clipped');
