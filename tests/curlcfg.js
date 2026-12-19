// scripts/curlcfg.sh's curl_cfg_quote against a real curl: package-signed.sh
// hands the dev and signing passwords to curl in a config on stdin (-K -),
// and a password with a quote, a backslash or a line break must arrive as
// itself, not end the value early or start another config line. A local
// server reads back what curl sent: the user (basic auth) and a form-string.
// Skipped, not failed, where bash or curl is missing.
const http = require('http');
const path = require('path');
const { spawn, spawnSync } = require('child_process');

const root = path.resolve(__dirname, '..');
const lib = path.join(root, 'scripts', 'curlcfg.sh');

for (const tool of ['bash', 'curl']) {
    if (spawnSync(tool, ['--version']).status !== 0) {
        console.log(`curlcfg: skipped (no ${tool})`);
        process.exit(0);
    }
}

const passwords = [
    'plain',
    'with "quotes"',
    'back\\slash\\',
    'ends with a quote"',
    'line\nbreak\noutput = /tmp/x',
    'tab\tand\rreturn',
    "it's $HOME `x` %s",
];

const server = http.createServer((req, res) => {
    let body = '';
    req.on('data', (c) => (body += c));
    req.on('end', () => {
        const auth = (req.headers.authorization || '').replace(/^Basic /, '');
        const user = Buffer.from(auth, 'base64').toString('utf8');
        const m = body.match(/name="passwd"\r\n\r\n([\s\S]*?)\r\n--/);
        res.end(JSON.stringify({ user, passwd: m ? m[1] : null }));
    });
});

function send(port, pw) {
    // The same shape as package-signed.sh's config, the password passed in
    // the environment.
    const script = `source "${lib}"
{ printf 'user = %s\\n' "$(curl_cfg_quote "rokudev:$PW")"; printf 'form-string = %s\\n' "$(curl_cfg_quote "passwd=$PW")"; } |
  curl -sf -K - -F mysubmit=Package "http://127.0.0.1:${port}/"`;
    return new Promise((resolve) => {
        const p = spawn('bash', ['-c', script], { env: { ...process.env, PW: pw } });
        let out = '';
        p.stdout.on('data', (c) => (out += c));
        p.on('close', (code) => resolve({ code, out }));
    });
}

server.listen(0, '127.0.0.1', async () => {
    const { port } = server.address();
    const errors = [];
    for (const pw of passwords) {
        const { code, out } = await send(port, pw);
        let got = {};
        try {
            got = JSON.parse(out);
        } catch (e) {
            got = {};
        }
        if (code !== 0) errors.push(`${JSON.stringify(pw)}: curl exited ${code}`);
        else if (got.user !== `rokudev:${pw}`) errors.push(`${JSON.stringify(pw)}: user arrived as ${JSON.stringify(got.user)}`);
        else if (got.passwd !== pw) errors.push(`${JSON.stringify(pw)}: form-string arrived as ${JSON.stringify(got.passwd)}`);
    }
    server.close();
    if (errors.length) {
        for (const e of errors) console.error(`curlcfg: ${e}`);
        process.exit(1);
    }
    console.log(`curlcfg: ${passwords.length} passwords reach curl intact`);
});
