# shellcheck shell=sh disable=SC2034
# Void Linux, glibc, x86_64: the PRIMARY OS (desktop layer fully supported here only).
# runit: services are enabled by linking /etc/sv/<svc> into /var/service.
# glibc, not musl: the aws-cli v2 bundle and several mise-installed binaries are glibc-only.
# emacs-gtk3 exists on x86_64 only: the emacs template is nocross, so no aarch64 builds.

PKGS_CORE="zsh git curl unzip fontconfig emacs-gtk3
  zsh-autosuggestions zsh-syntax-highlighting qemu-ga"

# xrdb: xfce's xinitrc calls it (xorg-minimal doesn't ship it).
# Panel plugins: see xfce/xfconf/xfce4-panel.xml. Audio: PipeWire (+ its pulse server for the
# volume plugin and pavucontrol), wired up in os_desktop_configure.
PKGS_DESKTOP="xorg-minimal xorg-fonts xrdb mesa-dri dbus elogind xfce4 lightdm lightdm-gtk-greeter
  i3 rofi picom feh arc-theme papirus-icon-theme xdg-user-dirs chromium xdg-utils
  xfce4-i3-workspaces-plugin xfce4-pulseaudio-plugin xfce4-battery-plugin
  pipewire wireplumber alsa-pipewire pavucontrol
  xfce4-screenshooter
  zathura zathura-pdf-mupdf xarchiver thunar-archive-plugin"

os_pkg_update() {
	as_root xbps-install -Syu xbps
	as_root xbps-install -Syu
}

# Only the missing ones: xbps-install prints "ERROR: Package already installed" otherwise.
# shellcheck disable=SC2086,SC2048 # package lists are meant to word-split
os_pkg_install() {
	missing=
	for p in $*; do
		xbps-query "$p" >/dev/null 2>&1 || missing="$missing $p"
	done
	[ -z "$missing" ] || as_root xbps-install -Sy $missing
}

os_desktop_prepare() { :; }

# PipeWire the Void Handbook way: pipewire starts wireplumber + pipewire-pulse itself (conf.d
# links), and is started per session by XDG autostart (no runit service: it runs as the user).
# ALSA apps go through pipewire too (alsa-pipewire links).
os_desktop_configure() {
	as_root mkdir -p /etc/pipewire/pipewire.conf.d /etc/alsa/conf.d
	root_link /usr/share/examples/wireplumber/10-wireplumber.conf /etc/pipewire/pipewire.conf.d/10-wireplumber.conf
	root_link /usr/share/examples/pipewire/20-pipewire-pulse.conf /etc/pipewire/pipewire.conf.d/20-pipewire-pulse.conf
	root_link /usr/share/alsa/alsa.conf.d/50-pipewire.conf /etc/alsa/conf.d/50-pipewire.conf
	root_link /usr/share/alsa/alsa.conf.d/99-pipewire-default.conf /etc/alsa/conf.d/99-pipewire-default.conf
	root_link /usr/share/applications/pipewire.desktop /etc/xdg/autostart/pipewire.desktop
}

sv_enable() {
	[ -e "/var/service/$1" ] || as_root ln -s "/etc/sv/$1" /var/service/
}

os_enable_services() {
	sv_enable qemu-ga || true
	sv_enable dbus
	sv_enable elogind
	sv_enable lightdm # starts it immediately on runit
}

os_set_shell() { as_root usermod -s "$1" "$(id -un)"; }
