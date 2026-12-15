#!/bin/bash
# tools/release-build.sh <tag> [outdir]: build the release files for a tag. It uploads nothing.
#
#   git tag -s -a v2026.12.16.0000 -m "what changed"      # annotated (and signed) tag, made by hand
#   tools/release-build.sh v2026.12.16.0000                # builds into ./dist after running every gate
#
# CI (.github/workflows/release.yml) runs this on a tag push, then attests and publishes dist/.
# Run it locally first to see exactly what CI would build.
#
# Output (outdir, default ./dist):
#   layerdesk-<ver>.tar.gz          git archive of the tag (honours .gitattributes export-ignore)
#   layerdesk-<ver>.tar.gz.sha256   "<sha256>  <file>"; install.sh checks the download against it
#   install.sh                      the installer with <ver> stamped in (what users curl)
#   SHA256SUMS                      checksums of the three files above (CI attests them; sign it for local builds)
#   RELEASE_NOTES.md                the tag message (subject and body, no signature)
#
# Env: REQUIRE_MAIN=1  refuse a tag whose commit is not reachable from origin/main (CI sets it)
set -euo pipefail

die() {
  echo "error: $*" >&2
  exit 1
}
say() { echo ">> $*"; }

tag=${1:-}
[ -n "$tag" ] || die "usage: $0 vYYYY.MM.DD.NNNN [outdir]"
[[ $tag =~ ^v[0-9]{4}\.[0-9]{2}\.[0-9]{2}\.[0-9]{4}$ ]] ||
  die "tag must look like v2026.12.16.0000 (date + four-digit counter), got '$tag'"
ver=${tag#v}

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
out=${2:-$root/dist}

git rev-parse -q --verify "refs/tags/$tag" >/dev/null || die "no such tag: $tag"
[ "$(git cat-file -t "refs/tags/$tag")" = tag ] || die "$tag is a lightweight tag: use git tag -a (the message is the release notes)"
if [ "${REQUIRE_MAIN:-0}" = 1 ]; then
  git merge-base --is-ancestor "$tag^{commit}" origin/main || die "$tag is not on origin/main"
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/layerdesk-build.XXXXXX")
trap 'rm -rf "$work"' EXIT

# Everything below works on a clean checkout of the tag, not on your working tree.
say "checking out $tag"
git clone -q --no-hardlinks "$root" "$work/src"
git -C "$work/src" -c advice.detachedHead=false checkout -q "$tag"
src=$work/src

say "running the gates on the tagged commit"
"$src/tools/check.sh"

say "building the tarball"
rm -rf "$out"
mkdir -p "$out"
tarball=layerdesk-$ver.tar.gz
git -C "$src" archive --format=tar --prefix=layerdesk/ "$tag" | gzip -9n >"$out/$tarball"

# what must and must not be in it
list=$work/tar.list
tar -tzf "$out/$tarball" >"$list"
for must in layerdesk/install.sh layerdesk/setup.sh layerdesk/LICENSE layerdesk/THIRD-PARTY.md layerdesk/seed/desktop/.config/i3/config.d/10-webapps.conf; do
  grep -qx "$must" "$list" || die "tarball is missing $must"
done
if grep -E -i -q '^layerdesk/(test|tools|images|\.github|\.git)(/|$)|monaco|\.DS_Store|\.layerdesk-bak\.' "$list"; then
  die "tarball contains files that must not ship:
$(grep -E -i '^layerdesk/(test|tools|images|\.github|\.git)(/|$)|monaco|\.DS_Store|\.layerdesk-bak\.' "$list" | head)"
fi

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else shasum -a 256 "$@"; fi
}
(cd "$out" && sha256 "$tarball" >"$tarball.sha256")

say "stamping install.sh with $ver"
n=$(grep -c '__LAYERDESK_VERSION__' "$src/install.sh" || true)
[ "$n" = 1 ] || die "install.sh must contain __LAYERDESK_VERSION__ exactly once, found $n"
sed "s/__LAYERDESK_VERSION__/$ver/" "$src/install.sh" >"$out/install.sh"
chmod 755 "$out/install.sh"
sh -n "$out/install.sh"
grep -q "VERSION=\"$ver\"" "$out/install.sh" || die "stamping failed"

(cd "$out" && sha256 "$tarball" "$tarball.sha256" install.sh >SHA256SUMS)
# subject + body only: %(contents) would also include the PGP block of a signed tag
git for-each-ref --format='%(contents:subject)%0a%0a%(contents:body)' "refs/tags/$tag" >"$out/RELEASE_NOTES.md"

say "release files in $out:"
for f in "$tarball" "$tarball.sha256" install.sh SHA256SUMS RELEASE_NOTES.md; do
  echo "   $(wc -c <"$out/$f" | tr -d ' ') bytes  $f"
done
cat "$out/SHA256SUMS"
