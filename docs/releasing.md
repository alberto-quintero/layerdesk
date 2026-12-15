# Releasing (maintainer)

Releases are made from tags and built by CI; nothing is uploaded by hand.

## Version format

`vYYYY.MM.DD.NNNN`: the date, then a four-digit counter that starts at `0000` and goes up for each
release the same day (`v2026.12.16.0000`, `v2026.12.16.0001`, ...). Always zero-padded: Git sorts
version tags by number, and a mix of padded and unpadded counters sorts wrongly. The release workflow
only fires for tags of exactly this shape.

## Steps

1. Merge to `main` and wait for CI to be green.
2. Make a **signed, annotated** tag on the commit. The message becomes the release notes:

   ```sh
   git tag -s -a v2026.12.16.0000 -m "Short summary" -m "- change one" -m "- change two"
   ```

3. (Optional) see exactly what CI will build; this runs every gate on the tagged commit and writes
   `dist/` without uploading anything:

   ```sh
   tools/release-build.sh v2026.12.16.0000
   ```

4. Push the tag:

   ```sh
   git push origin v2026.12.16.0000
   ```

CI (`.github/workflows/release.yml`) re-runs the gates, builds the files, attests their provenance
and creates the GitHub release with them. A tag whose commit is not on `main` is refused.

## What a release contains

| File | What |
|---|---|
| `layerdesk-<ver>.tar.gz` | `git archive` of the tag (`.gitattributes` leaves out `test/`, `tools/`, `.github/`) |
| `layerdesk-<ver>.tar.gz.sha256` | checked by `install.sh` after the download |
| `install.sh` | the installer with the version stamped in; this is what `releases/latest/download/install.sh` serves |
| `SHA256SUMS` | checksums of the files above; CI attests them (`gh attestation verify`) |

## If something goes wrong

A published release is never edited or replaced: if a file is wrong, delete the release **and** the
tag, fix the cause, and release again with the next counter. Nobody should be pointed at a changed file
under an old version.

## Images (later)

Installer images (ISO and VM) are built locally, signed with the maintainer's GPG key
(`gpg --detach-sign SHA256SUMS`) and attached to an existing release with `gh release upload`. They
are not part of the CI build.
