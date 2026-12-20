---
description: Bump build_version and tag the release; the off-repo signer delivers the signed .pkg for the Roku beta channel
argument-hint: "[patch|minor|major] (default: patch)"
---

Ship a release. Argument selects which version component to bump; default patch.

**Confirm with me before pushing the tag** — the tag is the real ship gate, not
the merge.

1. Make sure the tree is clean and on `main` with everything merged.

2. Bump the version in `manifest` (`major_version` / `minor_version` /
   `build_version` are separate lines — patch means `build_version`).

3. Verify `bs_const=DEBUG=false` in `manifest`. A debug build must never ship:
   it logs item titles and server URLs.

4. Lint must be clean:
   ```bash
   npm run lint
   ```

5. Commit the bump, push, and tag `vX.Y.Z`. The tag fires `build.yml`, which
   publishes a GitHub Release with the sideload zip attached.

6. Signing is automatic. A signer on the owner's network (outside this repo)
   picks the release up, signs the zip on an idle Roku and sends the `.pkg`
   to the owner. Wait for that message; do not touch the dev Roku meanwhile,
   the signer re-keys it.

7. Remind me the upload is manual: developer.roku.com, the channel's
   **Package Upload**, then the beta channel. There is no API.

**Fallback only** (the signer is down): `bash scripts/package-signed.sh`
signs on a physical dev Roku (`ROKU_DEV_TARGET` and `ROKU_DEV_PASSWORD` set;
Roku provides no offline signer) and writes
`out/sashimi-signed-<version>.pkg`. Send me that file instead.
