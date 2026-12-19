// Release guards on the manifest (part of `npm test`, so CI's build job runs
// it on every push and tag):
// - DEBUG must be false. A DEBUG build prints titles and server URLs to the
//   LAN-readable console on port 8085, and nothing else stopped a tag cut
//   from a debugging checkout from being released and signed.
// - package.json's version must match the manifest's, which is bumped by hand.
// With --tag vX.Y.Z it also checks the tag names the manifest's version (the
// release job). --manifest <file> checks that file instead of the source
// manifest: CI points it at the one inside the packaged zip, which is what
// the release ships.
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const arg = (name) => {
    const at = process.argv.indexOf(name);
    return at >= 0 ? process.argv[at + 1] || '' : undefined;
};
const manifestPath = arg('--manifest') || path.join(root, 'manifest');
const lines = fs.readFileSync(manifestPath, 'utf8').split(/\r?\n/);
const field = (k) => {
    const l = lines.find((x) => x.startsWith(k + '='));
    return l === undefined ? undefined : l.slice(k.length + 1).trim();
};

const errors = [];
const consts = lines.filter((l) => l.startsWith('bs_const='));
if (consts.length !== 1 || !/(^|;)\s*DEBUG\s*=\s*false\s*(;|$)/i.test(consts[0].slice('bs_const='.length))) {
    errors.push('manifest must carry bs_const=DEBUG=false (restore it after a debug build)');
}
const version = `${field('major_version')}.${field('minor_version')}.${field('build_version')}`;
const pkg = JSON.parse(fs.readFileSync(path.join(root, 'package.json'), 'utf8')).version;
if (pkg !== version) errors.push(`package.json version ${pkg} != manifest ${version}`);
const tag = arg('--tag');
if (tag !== undefined && tag !== `v${version}`) errors.push(`tag ${tag} != manifest v${version}`);
if (errors.length) {
    for (const e of errors) console.error(`manifest: ${e}`);
    process.exit(1);
}
console.log(`manifest: DEBUG=false, version ${version}`);
