#!/bin/sh
# Offline test of install.sh: option parsing, version check, --download, argument pass-through.
# A fake curl serves a fake tarball; the fake setup.sh just prints the arguments it receives.
#   sh test/install-test.sh
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d "${TMPDIR:-/tmp}/layerdesk-itest.XXXXXX")
trap 'rm -rf "$T"' EXIT INT TERM
fail=0

mkdir -p "$T/pkg/layerdesk" "$T/srv" "$T/bin" "$T/home"
# shellcheck disable=SC2016 # the single quotes are intended: this is the fake script's own code
printf '#!/bin/sh\nprintf "SETUP-ARGS:"; for a in "$@"; do printf " [%%s]" "$a"; done; echo\n' >"$T/pkg/layerdesk/setup.sh"
tar -czf "$T/srv/layerdesk-1.0.tar.gz" -C "$T/pkg" layerdesk
(cd "$T/srv" && if command -v sha256sum >/dev/null 2>&1; then sha256sum layerdesk-1.0.tar.gz; else shasum -a 256 layerdesk-1.0.tar.gz; fi >layerdesk-1.0.tar.gz.sha256)

# fake curl: "... -o <file> <url>" -> copy <basename url> from $T/srv (404-like failure if absent)
cat >"$T/bin/curl" <<EOF
#!/bin/sh
out=; url=
while [ \$# -gt 0 ]; do
	case \$1 in -o) out=\$2; shift 2 ;; -*) shift ;; *) url=\$1; shift ;; esac
done
f="$T/srv/\$(basename "\$url")"
[ -f "\$f" ] || exit 22
cp "\$f" "\$out"
EOF
chmod +x "$T/bin/curl"

run() { env HOME="$T/home" XDG_DATA_HOME="$T/home/.local/share" PATH="$T/bin:$PATH" TMPDIR="$T" sh "$ROOT/install.sh" "$@" 2>&1; }
ok() { printf 'ok   %s\n' "$1"; }
bad() {
	printf 'FAIL %s\n%s\n' "$1" "$2"
	fail=1
}
expect() { # name, output, needle
	case $2 in *"$3"*) ok "$1" ;; *) bad "$1" "wanted: $3
got: $2" ;; esac
}
refute() { # name, output, needle
	case $2 in *"$3"*) bad "$1" "did not want: $3
got: $2" ;; *) ok "$1" ;; esac
}

o=$(run --version 1.0 --only core --dry-run)
expect "passes setup.sh options through" "$o" "SETUP-ARGS: [--only] [core] [--dry-run]"
refute "--version is not passed to setup.sh" "$o" "[--version]"

o=$(run --version 1.0 --note "a b")
expect "keeps arguments with spaces intact" "$o" "[--note] [a b]"

rm -rf "$T/home/.local/share/layerdesk"
o=$(run --download --version 1.0)
expect "--download unpacks" "$o" "nothing outside that folder"
refute "--download does not run setup.sh" "$o" "SETUP-ARGS"
if [ -f "$T/home/.local/share/layerdesk/setup.sh" ]; then ok "--download left the code to read"; else bad "--download left the code to read" "setup.sh missing"; fi

o=$(run --version 9.9 || true)
expect "unknown version fails (no such tarball)" "$o" "layerdesk 9.9"
o=$(run --version 1.0/../x || true)
expect "path-like version is rejected" "$o" "invalid version"
o=$(run --version || true)
expect "--version without a value is rejected" "$o" "needs a value"
o=$(run --help)
expect "--help prints usage without reading its own file" "$o" "--download"

printf 'bad sha\n' >"$T/srv/layerdesk-1.0.tar.gz.sha256"
o=$(run --version 1.0 || true)
expect "sha256 mismatch aborts" "$o" "sha256 mismatch"

[ "$fail" = 0 ] && echo "all install.sh tests passed" || exit 1
