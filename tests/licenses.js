// The licence texts in licenses/ must be the real ones, byte for byte: a
// whitespace-stripping pass once ate the final "t" of four OFL lines
// ("Copyrigh", "Reserved Fon"), which LicensesTests' paragraph checks could
// not see. Part of `npm test`.
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const read = (p) => fs.readFileSync(path.join(root, p));
const sha256 = (buf) => crypto.createHash('sha256').update(buf).digest('hex');

// SIL Open Font License 1.1 from its "SIL OPEN FONT LICENSE Version 1.1"
// heading to the end, as shipped with Google Fonts / OFL font releases
// (three independent copies agree on these bytes).
const OFL_BODY_SHA256 = 'f19c674290e5dc79f02e8efe16139ab56a06a7128876f5b1579ffd0db5bc897e';
const INTER_HEADER = [
    'Copyright (c) 2016 The Inter Project Authors (https://github.com/rsms/inter)',
    '',
    'This Font Software is licensed under the SIL Open Font License, Version 1.1.',
    'This license is copied below, and is also available with a FAQ at:',
    'http://scripts.sil.org/OFL',
    '',
    '',
    '-----------------------------------------------------------',
    ''
].join('\n');

const failures = [];
const check = (name, ok) => { if (!ok) failures.push(name); };

const inter = read('licenses/Inter.txt').toString('utf8');
check('Inter.txt has no CR', !inter.includes('\r'));
check('Inter.txt starts with Inter\'s copyright and the OFL preamble', inter.startsWith(INTER_HEADER));
const at = inter.indexOf('SIL OPEN FONT LICENSE Version 1.1');
check('Inter.txt carries the OFL heading', at >= 0);
check('Inter.txt OFL body is the official text', at >= 0 && sha256(Buffer.from(inter.slice(at), 'utf8')) === OFL_BODY_SHA256);
for (const word of ['Copyright', 'Font Software', 'Reserved Font Name']) {
    check(`Inter.txt contains "${word}"`, inter.includes(word));
}
for (const cut of ['Copyrigh\n', 'Fon\n']) {
    check(`Inter.txt has no truncated "${cut.trim()}" at a line end`, !inter.includes(cut));
}

// bslib: the exact LICENSE of the bslib that bsc writes into the package.
const bslib = read('licenses/bslib.txt');
check('bslib.txt equals @rokucommunity/bslib/LICENSE', bslib.equals(read('node_modules/@rokucommunity/bslib/LICENSE')));
check('bslib.txt is MIT', bslib.toString('utf8').startsWith('MIT License\n\nCopyright (c) 2021 RokuCommunity\n'));

// What the package carries is what is checked here.
for (const f of ['Inter.txt', 'bslib.txt']) {
    const staged = path.join(root, 'out', 'licenses', f);
    check(`out/licenses/${f} matches licenses/${f}`, fs.existsSync(staged) && fs.readFileSync(staged).equals(read(`licenses/${f}`)));
}

// TMDB's terms require its notice wherever its logo is drawn: any component
// that shows the logo means Settings > Licenses must carry the notice.
const compDir = path.join(root, 'components');
const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]));
const logoUsers = walk(compDir).filter((f) => f.endsWith('.xml') && fs.readFileSync(f, 'utf8').includes('tmdb_logo'));
if (logoUsers.length) {
    check('TMDB logo is drawn, so Licenses.bs carries the TMDB notice',
        read('source/utils/Licenses.bs').toString('utf8').includes('This product uses the TMDB API but is not endorsed or certified by TMDB.'));
}

if (failures.length) {
    for (const f of failures) console.error(`FAIL ${f}`);
    console.error('licenses: FAILED');
    process.exit(1);
}
console.log('licenses: ALL PASSED');
