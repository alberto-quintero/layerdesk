# shellcheck shell=sh
# desktop: XFCE session with i3 as the window manager. X11 only (Linux now; FreeBSD later).

XFCONF_DIR="$HOME/.config/xfce4/xfconf/xfce-perchannel-xml"

# xfconf XML is COPIED, not linked: xfconfd rewrites these files with an atomic rename,
# which turns a symlink into a plain file. Copy while logged out (xfconfd flushes its
# cache over the files on logout). To keep changes made in the GUI, copy them back
# into xfce/xfconf/ (see README).
# The i3 workspaces panel plugin is packaged on Void only. Elsewhere the stock XFCE pager plugin
# (part of xfce4-panel, reads the workspaces i3 exposes over EWMH) takes its place.
have_i3_workspaces_plugin() {
	for d in /usr/lib /usr/lib64 /usr/lib/*-linux-gnu; do
		[ -e "$d/xfce4/panel/plugins/libi3workspaces.so" ] && return 0
	done
	return 1
}

install_xfconf() {
	if have_i3_workspaces_plugin; then
		for f in "$ROOT"/xfce/xfconf/*.xml; do
			copy_file "$f" "$XFCONF_DIR/$(basename "$f")"
		done
		# Panel plugin rc files (<plugin>-<id>.rc): copied too, the plugins rewrite them.
		# i3-workspaces: use_css=true, so the text inherits the panel colour in every theme.
		for f in "$ROOT"/xfce/panel/*.rc; do
			copy_file "$f" "$HOME/.config/xfce4/panel/$(basename "$f")"
		done
	else
		log "no i3 workspaces panel plugin on $OS: using the XFCE pager plugin instead"
		tmp_xml=$(mktemp "${TMPDIR:-/tmp}/layerdesk-panel.XXXXXX")
		for f in "$ROOT"/xfce/xfconf/*.xml; do
			sed 's|value="i3-workspaces"|value="pager"|' "$f" >"$tmp_xml"
			copy_file "$tmp_xml" "$XFCONF_DIR/$(basename "$f")"
		done
		rm -f "$tmp_xml"
	fi
	# A saved session would bring xfwm4/xfdesktop back; we run from the failsafe session.
	run rm -rf "$HOME/.cache/sessions"
}

# Browser: Chromium family (app-mode web apps need it; Firefox has no equivalent). Chromium on
# Void/Arch/Fedora; Google Chrome on Ubuntu, whose chromium package is a snap (see os/ubuntu.sh).
# The OS file may set BROWSER_POLICY_DIR / BROWSER_DESKTOP / BROWSER_BIN; defaults are Chromium's.
# A managed policy force-installs Bitwarden from the Web Store (pinned to the toolbar) and turns
# the browser's own password manager off so the two do not both prompt. Policies apply to every
# profile; the extension arrives the first time the browser starts online. Then it becomes the
# default for links (xdg + XFCE's preferred application, ~/.config/xfce4/helpers.rc).
BITWARDEN_ID=nngceckbapebfimnlniiiahkandclblb

install_browser() {
	policy=${BROWSER_POLICY_DIR:-/etc/chromium/policies/managed}/layerdesk.json
	want=$(
		cat <<EOF
{
  "ExtensionSettings": {
    "$BITWARDEN_ID": {
      "installation_mode": "force_installed",
      "update_url": "https://clients2.google.com/service/update2/crx",
      "toolbar_pin": "force_pinned"
    }
  },
  "PasswordManagerEnabled": false,
  "DefaultBrowserSettingEnabled": false
}
EOF
	)
	if [ "$(cat "$policy" 2>/dev/null)" != "$want" ]; then
		as_root mkdir -p "$(dirname "$policy")"
		printf '%s\n' "$want" | write_root_file "$policy"
	fi
	if have xdg-settings; then
		snapshot_user_file "$HOME/.config/mimeapps.list"
		run xdg-settings set default-web-browser "${BROWSER_DESKTOP:-chromium.desktop}" ||
			warn "could not set the default browser (${BROWSER_DESKTOP:-chromium.desktop} missing?)"
	fi
	copy_file "$ROOT/xfce/helpers.rc" "$HOME/.config/xfce4/helpers.rc"
}

# Default applications. PDFs: zathura (Chromium would otherwise open them in a browser tab).
# Archives: xarchiver registers itself for archive mime types; thunar-archive-plugin adds
# "Extract here" / "Create archive" to Thunar's right-click menu.
install_defaults() {
	have xdg-mime || return 0
	snapshot_user_file "$HOME/.config/mimeapps.list"
	[ -f /usr/share/applications/org.pwmt.zathura.desktop ] || return 0
	run xdg-mime default org.pwmt.zathura.desktop application/pdf ||
		warn "could not set the default PDF viewer"
}

# One wallpaper per theme (wallpapers/gen.py), linked to where the theme files expect them.
# NOT under ~/.local/share/layerdesk: that is where install.sh unpacks the release (the code itself),
# and a link inside it would point at its own target.
install_wallpapers() {
	for f in "$ROOT"/wallpapers/*.png; do
		[ -f "$f" ] || continue
		link_file "$f" "$HOME/.config/layerdesk/wallpapers/$(basename "$f")"
	done
}

# Login screen (lightdm-gtk-greeter): dark Arc theme + the standard-dark wallpaper. The greeter
# runs as the lightdm user before anyone is logged in, so it cannot read $HOME or follow the
# chosen theme: the picture is copied to a system folder and the look is fixed to the default.
# xfce4-screensaver's lock screen reuses this file, so it gets the same look.
install_greeter() {
	img=/usr/share/backgrounds/layerdesk/login.png
	if ! cmp -s "$ROOT/wallpapers/standard-dark.png" "$img" 2>/dev/null; then
		as_root mkdir -p "$(dirname "$img")"
		[ "${DRY_RUN:-0}" = 1 ] || record rootfile "$img" ""
		as_root cp "$ROOT/wallpapers/standard-dark.png" "$img"
		as_root chmod 644 "$img"
	fi
	conf=/etc/lightdm/lightdm-gtk-greeter.conf
	want=$(
		cat <<EOF
# layerdesk (setup.sh rewrites this file)
[greeter]
background=$img
user-background=false
theme-name=Arc-Dark
icon-theme-name=Papirus-Dark
font-name=JetBrains Mono 10
clock-format=%a %d %b  %H:%M
indicators=~host;~spacer;~clock;~spacer;~session;~power
EOF
	)
	[ "$(cat "$conf" 2>/dev/null)" = "$want" ] && return 0
	printf '%s\n' "$want" | write_root_file "$conf"
}

init_theme_state() {
	state="${XDG_STATE_HOME:-$HOME/.local/state}/layerdesk/theme"
	[ -f "$state" ] && return 0
	run mkdir -p "$(dirname "$state")"
	[ "$DRY_RUN" = 1 ] || record file "$state"
	[ "$DRY_RUN" = 1 ] || echo standard-dark >"$state" # the default; kept across logins and re-runs
}

# OSes the desktop layer is tested on (full install, login, uninstall): Void first, then Arch and
# Fedora. Others (Ubuntu, ...) get the core layer; their desktop package list is best effort.
LAYERDESK_DESKTOP_OSES="void arch fedora"

layer_desktop() {
	case " $LAYERDESK_DESKTOP_OSES " in
	*" $OS "*) ;;
	*)
		if [ "${LAYERDESK_FORCE_DESKTOP:-0}" != 1 ]; then
			warn "the desktop layer is supported on: $LAYERDESK_DESKTOP_OSES. Skipped on '$OS'."
			warn "LAYERDESK_FORCE_DESKTOP=1 to try anyway (best effort, untested)."
			return 0
		fi
		;;
	esac
	# shellcheck disable=SC2034 # read by setup.sh for the closing hint
	DESKTOP_INSTALLED=1
	os_desktop_prepare
	os_pkg_install "$PKGS_DESKTOP"
	os_desktop_configure
	link_tree "$ROOT/dotfiles/desktop"
	# defaults the user is expected to edit or delete (web apps): copied once, never overwritten
	seed_tree "$ROOT/seed/desktop"
	install_wallpapers
	install_greeter
	install_browser
	install_defaults
	install_xfconf
	init_theme_state
	have xdg-user-dirs-update && run xdg-user-dirs-update
	# Last: on Void, enabling lightdm starts it immediately.
	os_enable_services
}
