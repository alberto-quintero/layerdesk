#!/bin/bash
# tools/check.sh: every gate for a change or a release. Run it from anywhere: it checks the repo it lives in.
#   CI runs it on each pull request; tools/release-build.sh runs it on the tagged commit.
#
# Needs: git, xmllint, shellcheck (or docker), docker (the uninstall test must run as root in a container).
# Optional: i3 + xvfb-run, to validate the i3 config.
#   --no-docker   skip the docker steps (the uninstall test, and shellcheck if it is not installed)
set -euo pipefail

docker_ok=1
for a in "$@"; do
  case $a in
  --no-docker) docker_ok=0 ;;
  -h | --help)
    sed -n '2,8p' "${BASH_SOURCE[0]}"
    exit 0
    ;;
  *)
    echo "unknown option: $a" >&2
    exit 2
    ;;
  esac
done

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"

die() {
  echo "error: $*" >&2
  exit 1
}
say() { echo ">> $*"; }

command -v git >/dev/null || die "git is required"
git rev-parse --git-dir >/dev/null 2>&1 || die "$root is not a git checkout"

# --- the files this checkout contains -------------------------------------------------------------
say "gate: required files"
for must in LICENSE README.md THIRD-PARTY.md CONTRIBUTING.md SECURITY.md install.sh setup.sh docs/getting-started.md; do
  [ -f "$must" ] || die "missing required file: $must"
done

say "gate: nothing that must not ship (by file name)"
bad=$(git ls-files | grep -i -E 'monaco|\.layerdesk-bak\.|\.DS_Store|\.tar\.gz$|(^|/)dist/|(^|/)\.env|\.(pem|key)$|id_(rsa|ed25519|ecdsa)' || true)
[ -z "$bad" ] || die "files that must not be committed:
$bad"

say "gate: no personal leftovers or secrets (by content)"
left=$(git grep -n -I -i -E 'albx|hostinger|192\.168\.|id_edaqcc|promox|quintero\.cc' -- . ':!tools/check.sh' || true)
[ -z "$left" ] || die "personal leftovers:
$left"
secrets=$(git grep -n -I -E 'BEGIN [A-Z ]*PRIVATE KEY|AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{30,}|glpat-[A-Za-z0-9_-]{20,}|xox[bp]-[A-Za-z0-9-]{10,}' -- . ':!tools/check.sh' || true)
[ -z "$secrets" ] || die "possible secrets:
$secrets"

say "gate: nothing writes into the install dir"
# ~/.local/share/layerdesk is where install.sh unpacks the release (the code). Data, links and state go
# elsewhere: a path under it would be inside the tree that an update deletes and replaces.
into=$(git grep -n -E 'local/share/layerdesk/' -- layers lib os dotfiles seed || true)
[ -z "$into" ] || die "paths inside the install dir (~/.local/share/layerdesk):
$into"

# --- shell scripts: every tracked *.sh, plus extensionless ones whose first line is a sh/bash shebang
scripts=()
while IFS= read -r f; do
  case $f in
  *.sh) scripts+=("$f") ;;
  *)
    if [ -f "$f" ] && head -n 1 "$f" 2>/dev/null | grep -q -E '^#!.*(/|env )(ba)?sh'; then scripts+=("$f"); fi
    ;;
  esac
done < <(git ls-files)
[ "${#scripts[@]}" -gt 0 ] || die "no shell scripts found"

say "gate: syntax (${#scripts[@]} scripts)"
for f in "${scripts[@]}"; do
  if head -n 1 "$f" | grep -q bash; then bash -n "$f"; else sh -n "$f"; fi
done

say "gate: xmllint"
git ls-files -z 'xfce/*.xml' | xargs -0 xmllint --noout --nowarning

say "gate: shellcheck"
if command -v shellcheck >/dev/null; then
  shellcheck -x "${scripts[@]}"
elif [ "$docker_ok" = 1 ] && command -v docker >/dev/null; then
  docker run --rm -v "$root":/mnt:ro -w /mnt koalaman/shellcheck:stable -x "${scripts[@]}"
else
  die "shellcheck not found (install it, or install docker)"
fi

# --- i3 config: the main file alone and with the seeded web-apps file (i3 refuses a mode defined twice)
say "gate: i3 config"
if command -v i3 >/dev/null && command -v xvfb-run >/dev/null; then
  h=$(mktemp -d)
  trap 'rm -rf "$h"' EXIT
  mkdir -p "$h/.config/i3/config.d"
  cp dotfiles/desktop/.config/i3/config "$h/.config/i3/config"
  HOME=$h xvfb-run -a i3 -C -c "$h/.config/i3/config"
  cp seed/desktop/.config/i3/config.d/*.conf "$h/.config/i3/config.d/"
  HOME=$h xvfb-run -a i3 -C -c "$h/.config/i3/config"
else
  echo "   skipped: i3 and xvfb-run are not installed"
fi

# --- tests
say "gate: installer test (offline)"
out=$(sh test/install-test.sh)
echo "$out" | tail -n 1
echo "$out" | grep -q "all install.sh tests passed" || die "install test failed:
$out"

say "gate: backup + uninstall test (ubuntu container, as root)"
if [ "$docker_ok" = 1 ] && command -v docker >/dev/null; then
  un=$(docker run --rm -v "$root":/m:ro ubuntu:24.04 sh /m/test/uninstall-test.sh 2>&1 || true)
  echo "$un" | tail -n 1
  echo "$un" | grep -q "all uninstall tests passed" || die "uninstall test failed:
$un"
else
  echo "   skipped: docker not available or --no-docker"
fi

say "all gates passed"
