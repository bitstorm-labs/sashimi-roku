// Sideloads the packaged sashimi.zip (`npm run package`) onto the dev Roku:
// `npm run deploy`, or `npm run dev` to package first. The device and its
// developer password come from ROKU_DEV_TARGET and ROKU_DEV_PASSWORD and are
// read here, never put on a command line, where any local process could read
// them with ps.
const path = require('path');
const fs = require('fs');
const { rokuDeploy } = require('roku-deploy');

const root = path.resolve(__dirname, '..');
const zip = path.join(root, 'sashimi.zip');
const host = process.env.ROKU_DEV_TARGET;
const password = process.env.ROKU_DEV_PASSWORD;

if (!host || !password) {
    console.error('sideload: set ROKU_DEV_TARGET and ROKU_DEV_PASSWORD');
    process.exit(1);
}
if (!fs.existsSync(zip)) {
    console.error('sideload: no sashimi.zip, run `npm run package` first');
    process.exit(1);
}

rokuDeploy
    .publish({ host, password, outDir: root, outFile: 'sashimi.zip', retainDeploymentArchive: true })
    .then(
        () => console.log(`sideload: installed on ${host}`),
        (e) => {
            console.error(`sideload: ${e.message}`);
            process.exit(1);
        }
    );
