#!/bin/sh
# layerdesk bootstrap:  curl -fsSL https://github.com/alberto-quintero/layerdesk/releases/latest/download/install.sh | sh
# Options and examples: sh install.sh --help
# Downloads a versioned tarball, verifies its sha256, unpacks it and (unless --download) runs setup.sh.
# Everything is inside main(), called on the last line: a truncated download runs nothing.
set -eu

usage() {
	cat <<'EOF'
layerdesk installer

  curl -fsSL https://github.com/alberto-quintero/layerdesk/releases/latest/download/install.sh | sh -s -- [options]

Installer options (anything else is passed on to setup.sh):
  --download        download and verify only: unpack to ~/.local/share/layerdesk and STOP,
                    so you can read the code first, then run its setup.sh yourself
  --version <ver>   install that release instead of the one this script is stamped with
  -h, --help        this text

setup.sh options (passed through):
  --only core|desktop   one layer only        --dry-run   show what would be done
  --no-backup           skip the config backup tarball
  --uninstall           undo a previous install (restores the files it moved aside)

Examples:
  ... | sh -s -- --download
  ... | sh -s -- --version 2026.12.15 --dry-run
  ... | sh -s -- --only core
EOF
}

main() {
	# Stamped with the release version by tools/release-build.sh; a clone or an unpacked tree keeps the placeholder.
	VERSION="__LAYERDESK_VERSION__"
	REPO_URL="https://github.com/alberto-quintero/layerdesk"
	DEST="${XDG_DATA_HOME:-$HOME/.local/share}/layerdesk"
	download_only=0

	# Installer options are taken out; the rest is rebuilt as "$@" for setup.sh, untouched.
	n=$#
	while [ "$n" -gt 0 ]; do
		a=$1
		shift
		n=$((n - 1))
		case $a in
		--download) download_only=1 ;;
		--version)
			[ "$n" -gt 0 ] || {
				echo "layerdesk: --version needs a value" >&2
				exit 1
			}
			VERSION=$1
			shift
			n=$((n - 1))
			;;
		-h | --help)
			usage
			exit 0
			;;
		*) set -- "$@" "$a" ;;
		esac
	done

	case $VERSION in
	__LAYERDESK*) # the unstamped template (this file read from a clone or an unpacked tree)
		echo "layerdesk: this copy is not stamped with a release. Use: --version <ver>, or curl -fsSL https://github.com/alberto-quintero/layerdesk/releases/latest/download/install.sh | sh" >&2
		exit 1
		;;
	*[!0-9A-Za-z._-]* | "")
		echo "layerdesk: invalid version '$VERSION'" >&2
		exit 1
		;;
	esac

	# Release assets live under the version's tag; LAYERDESK_BASE_URL overrides the whole directory (tests, mirrors).
	BASE_URL="${LAYERDESK_BASE_URL:-$REPO_URL/releases/download/v$VERSION}"

	for c in curl tar; do
		command -v "$c" >/dev/null 2>&1 || {
			echo "layerdesk: '$c' is required" >&2
			exit 1
		}
	done
	[ "$(id -u)" -ne 0 ] || {
		echo "layerdesk: run as your normal user (it uses sudo/doas when needed)" >&2
		exit 1
	}

	tmp=$(mktemp -d "${TMPDIR:-/tmp}/layerdesk-install.XXXXXX")
	trap 'rm -rf "$tmp"' EXIT INT TERM
	tarball="layerdesk-$VERSION.tar.gz"

	echo "==> layerdesk $VERSION"
	curl -fsSL --proto '=https' --tlsv1.2 -o "$tmp/$tarball" "$BASE_URL/$tarball"
	curl -fsSL --proto '=https' --tlsv1.2 -o "$tmp/$tarball.sha256" "$BASE_URL/$tarball.sha256"

	want=$(cut -d' ' -f1 <"$tmp/$tarball.sha256")
	if command -v sha256sum >/dev/null 2>&1; then
		got=$(sha256sum "$tmp/$tarball" | cut -d' ' -f1)
	elif command -v shasum >/dev/null 2>&1; then
		got=$(shasum -a 256 "$tmp/$tarball" | cut -d' ' -f1)
	else
		got=$(sha256 -q "$tmp/$tarball")
	fi
	[ "$got" = "$want" ] || {
		echo "layerdesk: sha256 mismatch for $tarball" >&2
		exit 1
	}
	echo "==> sha256 ok ($got)"

	# Replace the previous copy: dotfiles are symlinks into $DEST, so they follow the update.
	mkdir -p "$tmp/x" "$(dirname "$DEST")"
	tar -xzf "$tmp/$tarball" -C "$tmp/x"
	rm -rf "$DEST.new"
	mv "$tmp/x/layerdesk" "$DEST.new"
	rm -rf "$DEST"
	mv "$DEST.new" "$DEST"

	if [ "$download_only" = 1 ]; then
		echo "==> unpacked to $DEST"
		echo "    Nothing was run and nothing outside that folder was changed. Read it, then:"
		echo "      sh $DEST/setup.sh --dry-run    # shows what it would do"
		echo "      sh $DEST/setup.sh              # does it"
		exit 0
	fi

	# exec skips the EXIT trap, so clean up first.
	rm -rf "$tmp"
	trap - EXIT INT TERM
	exec sh "$DEST/setup.sh" "$@"
}

main "$@"
