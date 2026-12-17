#!/bin/sh
# Test of the manifest + --uninstall + first-install backup, on a throwaway HOME.
# Needs root (it exercises the root-file paths), so run it in a container:
#   docker run --rm -v "$PWD":/m:ro ubuntu:24.04 sh /m/test/uninstall-test.sh
set -eu

[ "$(id -u)" -eq 0 ] || {
	echo "run as root (in a container)" >&2
	exit 1
}
SRC=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T" /tmp/layerdesk-rootfiles' EXIT INT TERM
fail=0
ok() { printf 'ok   %s\n' "$1"; }
bad() {
	printf 'FAIL %s\n' "$1"
	fail=1
}
check() { # name, condition-command...
	n=$1
	shift
	if "$@"; then ok "$n"; else bad "$n"; fi
}

export HOME="$T/home"
ROOT="$T/repo"
export ROOT
mkdir -p "$HOME/.config/i3" "$HOME/.config/xfce4/xfconf" "$HOME/.config/mine" "$HOME/.local/bin" /tmp/layerdesk-rootfiles
mkdir -p "$ROOT/dotfiles/core" "$ROOT/dotfiles/desktop/.config/i3" "$ROOT/dotfiles/desktop/.config/layerdesk" "$ROOT/xfce" "$ROOT/fonts"
cp "$SRC/lib/common.sh" "$SRC/lib/uninstall.sh" "$T/"

# --- the user's own stuff, which must survive
echo "my zshrc" >"$HOME/.zshrc"
echo "my i3" >"$HOME/.config/i3/config"
echo "my xfce panel" >"$HOME/.config/xfce4/xfconf/panel.xml"
echo "foreign" >"$HOME/.config/mine/keep"
ln -s /nonexistent "$HOME/.config/mine/foreign-link"
echo "old greeter" >/tmp/layerdesk-rootfiles/greeter.conf
printf "[Default Applications]\ntext/html=mine.desktop\n" >"$HOME/.config/mimeapps.list"

# --- the repo's files
echo "layerdesk zshrc" >"$ROOT/dotfiles/core/.zshrc"
echo "layerdesk i3" >"$ROOT/dotfiles/desktop/.config/i3/config"
echo "layerdesk mode" >"$ROOT/dotfiles/desktop/.config/layerdesk/mode.sh"
echo "layerdesk panel" >"$ROOT/xfce/panel.xml"
# seeded defaults (the web apps): copied once, then the user's
mkdir -p "$ROOT/seed/desktop/.config/i3/config.d" "$ROOT/seed/desktop/.local/share/applications"
echo "seed webapps" >"$ROOT/seed/desktop/.config/i3/config.d/10-webapps.conf"
echo "seed app A" >"$ROOT/seed/desktop/.local/share/applications/layerdesk-a.desktop"
echo "seed app B" >"$ROOT/seed/desktop/.local/share/applications/layerdesk-b.desktop"
echo "seed app C" >"$ROOT/seed/desktop/.local/share/applications/layerdesk-c.desktop"
mkdir -p "$HOME/.config/gtk-3.0"
printf 'button { color: red; }\n@import url("layerdesk-panel.css");\n' >"$HOME/.config/gtk-3.0/gtk.css" # the user's rule + the line theme-mode adds
echo "panel css" >"$HOME/.config/gtk-3.0/layerdesk-panel.css"
mkdir -p "$HOME/.local/share/applications"
echo "my own C" >"$HOME/.local/share/applications/layerdesk-c.desktop" # already there before the install

# shellcheck disable=SC1091
. "$T/common.sh"
# shellcheck disable=SC1091
. "$T/uninstall.sh"
export DRY_RUN=0 ASSUME_YES=1 # DRY_RUN is overridden per call

# uninstall runs in its own shell with errexit ON, like setup.sh does: calling it from inside
# "if"/"||" would switch errexit off for the whole function and hide real failures
export T
cat >"$T/run-un.sh" <<'EOS'
set -eu
. "$T/common.sh"
. "$T/uninstall.sh"
os_set_shell() { echo "$1" >"$T/shell-set"; }
uninstall_all
EOS

install_ops() {
	link_tree "$ROOT/dotfiles/core"
	link_tree "$ROOT/dotfiles/desktop"
	seed_tree "$ROOT/seed/desktop"
	copy_file "$ROOT/xfce/panel.xml" "$HOME/.config/xfce4/xfconf/panel.xml"
	echo "new greeter" | write_root_file /tmp/layerdesk-rootfiles/greeter.conf
	echo "new file" | write_root_file /tmp/layerdesk-rootfiles/created.conf
	root_link /usr/share/zoneinfo /tmp/layerdesk-rootfiles/a-link
	# a tool editing your mimeapps.list in place, and a state file of ours in a fresh dir
	snapshot_user_file "$HOME/.config/mimeapps.list"
	echo "text/html=layerdesk.desktop" >>"$HOME/.config/mimeapps.list"
	snapshot_user_file "$HOME/.config/newstate"
	echo x >"$HOME/.config/newstate"
}

# a file we "installed" first (like the mise binary): it is the LAST thing undone, which once made
# the preview loop exit non-zero under set -e and silently skip the real uninstall
echo "fake mise" >"$HOME/.local/bin/mise"
record file "$HOME/.local/bin/mise"

# --- make_backup must survive any mix of existing/missing files (a loop ending in a false test
# once killed the whole setup under set -e when the LAST candidate file did not exist)
cat >"$T/run-bk.sh" <<'EOS'
set -eu
. "$T/common.sh"
make_backup
echo "make_backup returned 0"
EOS
export HOME_ORIG="$HOME"
for case in none only-i3; do
	export HOME="$T/bk-$case"
	rm -rf "$HOME"
	mkdir -p "$HOME"
	[ "$case" = only-i3 ] && { mkdir -p "$HOME/.config/i3" && echo x >"$HOME/.config/i3/config"; }
	if sh "$T/run-bk.sh" >"$T/bk.out" 2>&1 && grep -q "make_backup returned 0" "$T/bk.out"; then
		ok "make_backup survives a home with: $case"
	else
		bad "make_backup survives a home with: $case"
	fi
done
export HOME="$HOME_ORIG"

# directories recorded once, like arch.sh does after building a theme
mkdir -p /usr/local/share/themes/Arc-Test/gtk-3.0 /tmp/layerdesk-rootfiles/not-ours
record rootdir /usr/local/share/themes/Arc-Test
record rootdir /tmp/layerdesk-rootfiles/not-ours # outside the allow-list: must survive

# --- first install: backup tarball, then the changes
make_backup
set -- "$HOME"/layerdesk-backup-*.tar.gz
check "backup tarball created" test -f "$1"
tar -tzf "$1" >"$T/tar.list"
check "tarball has your zshrc" grep -q '^\.zshrc$' "$T/tar.list"
check "tarball has your i3 config" grep -q 'i3/config' "$T/tar.list"
check "tarball is private (600)" test "$(stat -c %a "$1")" = 600

install_ops
check "zshrc is now our link" test -L "$HOME/.zshrc"
# shellcheck disable=SC2016 # the single-quoted script is meant to expand in the child shell
check "your zshrc was moved aside" sh -c 'cat "$HOME"/.zshrc.layerdesk-bak.* | grep -q "my zshrc"'
check "xfce panel copied" grep -q "layerdesk panel" "$HOME/.config/xfce4/xfconf/panel.xml"
check "root file replaced" grep -q "new greeter" /tmp/layerdesk-rootfiles/greeter.conf
check "seeded default was copied" grep -q "seed webapps" "$HOME/.config/i3/config.d/10-webapps.conf"
check "seeded file is a plain file, not a link" test ! -L "$HOME/.config/i3/config.d/10-webapps.conf"
check "a file already at a seed path is left alone" grep -q "my own C" "$HOME/.local/share/applications/layerdesk-c.desktop"
# the user edits one seed (A) and deletes another (the web-app config): updates must respect both
echo "edited by me" >>"$HOME/.local/share/applications/layerdesk-a.desktop"
rm -f "$HOME/.config/i3/config.d/10-webapps.conf"
record shell /bin/bash

# --- re-run changes nothing and records nothing
lines=$(wc -l <"$MANIFEST")
install_ops
check "re-run adds nothing to the manifest" test "$(wc -l <"$MANIFEST")" = "$lines"
check "re-run keeps your edit of a seeded file" grep -q "edited by me" "$HOME/.local/share/applications/layerdesk-a.desktop"
check "re-run does not bring back a seed you deleted" test ! -e "$HOME/.config/i3/config.d/10-webapps.conf"

# --- uninstall
if DRY_RUN=1 sh "$T/run-un.sh" >/dev/null 2>&1; then ok "--dry-run lists and exits 0"; else bad "--dry-run lists and exits 0"; fi
check "dry run left the install intact" test -L "$HOME/.zshrc"
if sh "$T/run-un.sh" >"$T/un.out" 2>&1; then ok "uninstall exits 0"; else bad "uninstall exits 0"; fi
check "uninstall printed its summary" grep -q "uninstalled" "$T/un.out"

check "your zshrc is back" grep -q "my zshrc" "$HOME/.zshrc"
check "your zshrc is a plain file again" test ! -L "$HOME/.zshrc"
check "your i3 config is back" grep -q "my i3" "$HOME/.config/i3/config"
check "your xfce panel is back" grep -q "my xfce panel" "$HOME/.config/xfce4/xfconf/panel.xml"
check "our mode file link is gone" test ! -e "$HOME/.config/layerdesk/mode.sh"
check "empty .config/layerdesk dir pruned" test ! -d "$HOME/.config/layerdesk"
check "root file restored" grep -q "old greeter" /tmp/layerdesk-rootfiles/greeter.conf
check "root file we created is gone" test ! -e /tmp/layerdesk-rootfiles/created.conf
check "root link we created is gone" test ! -L /tmp/layerdesk-rootfiles/a-link
check "login shell restored" test "$(cat "$T/shell-set" 2>/dev/null)" = /bin/bash
check "unrelated file untouched" test "$(cat "$HOME/.config/mine/keep")" = foreign
check "unrelated broken link untouched" test -L "$HOME/.config/mine/foreign-link"
# shellcheck disable=SC2016 # the single-quoted script is meant to expand in the child shell
check "mimeapps.list content is your original" sh -c 'grep -q mine.desktop "$HOME/.config/mimeapps.list" && ! grep -q layerdesk "$HOME/.config/mimeapps.list"'
check "state file we created is gone" test ! -e "$HOME/.config/newstate"
check "recorded theme dir removed" test ! -d /usr/local/share/themes/Arc-Test
check "rootdir outside the allow-list is NOT removed" test -d /tmp/layerdesk-rootfiles/not-ours
check "file we installed is gone" test ! -e "$HOME/.local/bin/mise"
check "unchanged seed is removed" test ! -e "$HOME/.local/share/applications/layerdesk-b.desktop"
check "edited seed is kept" grep -q "edited by me" "$HOME/.local/share/applications/layerdesk-a.desktop"
check "your pre-existing file at a seed path is kept" grep -q "my own C" "$HOME/.local/share/applications/layerdesk-c.desktop"
check "theme-mode's panel css is gone" test ! -e "$HOME/.config/gtk-3.0/layerdesk-panel.css"
check "your gtk.css rule is kept" grep -q "color: red" "$HOME/.config/gtk-3.0/gtk.css"
check "only our @import line left gtk.css" test -z "$(grep layerdesk-panel "$HOME/.config/gtk-3.0/gtk.css")"
printf '@import url("layerdesk-panel.css");\n' >"$HOME/.config/gtk-3.0/gtk.css"
uninstall_runtime_css
check "a gtk.css holding only our line is removed" test ! -e "$HOME/.config/gtk-3.0/gtk.css"
check "manifest removed" test ! -e "$MANIFEST"
# shellcheck disable=SC2016 # the single-quoted script is meant to expand in the child shell
check "no stray .layerdesk-bak files left" sh -c '! ls "$HOME"/.zshrc.layerdesk-bak.* >/dev/null 2>&1'

[ "$fail" = 0 ] && echo "all uninstall tests passed" || exit 1
