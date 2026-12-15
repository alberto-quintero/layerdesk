# shellcheck shell=sh disable=SC2034
# Ubuntu (and Debian-likes). Tested target: Ubuntu cloud image on Proxmox.

PKGS_CORE="zsh git curl unzip ca-certificates fontconfig emacs
  zsh-autosuggestions zsh-syntax-highlighting qemu-guest-agent"

# Browser: Ubuntu's chromium (and firefox) apt packages are snap shims, which break managed
# policies and app mode paths. Google Chrome comes from Google's own apt repo instead
# (os_desktop_prepare), same engine as Chromium. Its policy dir and desktop file differ.
# Chrome is amd64-only: on arm64 there is no browser package and os_desktop_prepare says so.
BROWSER_POLICY_DIR=/etc/opt/chrome/policies/managed
BROWSER_DESKTOP=google-chrome.desktop
PKGS_DESKTOP="xorg xfce4 xfce4-goodies xfce4-terminal lightdm lightdm-gtk-greeter
  i3-wm rofi picom feh arc-theme papirus-icon-theme xdg-user-dirs xdg-utils google-chrome-stable
  zathura zathura-pdf-poppler xarchiver thunar-archive-plugin"

apt_get() { as_root env DEBIAN_FRONTEND=noninteractive apt-get -y -q "$@"; }

os_pkg_update() { apt_get update; }

# Recommends kept on purpose: a desktop installed with --no-install-recommends misses
# pieces (dbus-x11, at-spi, polkit agents) in ways that are hard to debug.
# shellcheck disable=SC2086,SC2048 # package lists are meant to word-split
os_pkg_install() { apt_get install $*; }

os_desktop_prepare() {
	if [ "$(dpkg --print-architecture)" != amd64 ]; then
		warn "google-chrome-stable is amd64-only: no browser will be installed on $(dpkg --print-architecture)"
		PKGS_DESKTOP=$(printf '%s' "$PKGS_DESKTOP" | sed 's/ google-chrome-stable//')
		return 0
	fi
	log "google-chrome: Google apt repo (no snap)"
	as_root install -d -m 0755 /etc/apt/keyrings
	[ -e /etc/apt/keyrings/google-chrome.asc ] || [ "${DRY_RUN:-0}" = 1 ] || record rootfile /etc/apt/keyrings/google-chrome.asc ""
	as_root curl -fsSL https://dl.google.com/linux/linux_signing_key.pub \
		-o /etc/apt/keyrings/google-chrome.asc
	echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/google-chrome.asc] https://dl.google.com/linux/chrome/deb/ stable main" |
		write_root_file /etc/apt/sources.list.d/google-chrome.list
	os_pkg_update
}

os_enable_services() {
	as_root systemctl enable qemu-guest-agent || true
	as_root systemctl enable lightdm
	as_root systemctl set-default graphical.target
}

os_set_shell() { as_root usermod -s "$1" "$(id -un)"; }

# Void-only setup (PipeWire wiring); here the distro packages handle it.
os_desktop_configure() { :; }
