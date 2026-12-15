# shellcheck shell=sh disable=SC2034
# Arch Linux.

PKGS_CORE="zsh git curl unzip fontconfig emacs
  zsh-autosuggestions zsh-syntax-highlighting qemu-guest-agent"

PKGS_DESKTOP="xorg-server xfce4 xfce4-goodies lightdm lightdm-gtk-greeter
  i3-wm rofi picom feh papirus-icon-theme xdg-user-dirs chromium xdg-utils
  pipewire pipewire-pulse pipewire-alsa wireplumber pavucontrol
  zathura zathura-pdf-mupdf xarchiver thunar-archive-plugin"

os_pkg_update() { as_root pacman -Syu --noconfirm; }

# shellcheck disable=SC2086,SC2048 # package lists are meant to word-split
os_pkg_install() { as_root pacman -S --needed --noconfirm $*; }

# Arc (the GTK theme) is not in the official repos and upstream is unmaintained (last release 2022).
# Built from the upstream release tarball, GTK 2/3/4 only, and installed under /usr/local (never
# collides with pacman). The sha512 is the one pinned in the AUR arc-gtk-theme PKGBUILD, reviewed
# at AUR commit d92ee57d5d38aeca23e050ec236ef3897f3c5162.
ARC_VERSION=20221218
ARC_SHA512=5a84b717de022c673c6af260381542365550f629f43ae99c7ab8b22b4c09024403a1bc06279b40d3560e86d9810683c2e8337799a4cc67ef7aeb93223b5f56a1

os_desktop_prepare() {
	[ -d /usr/share/themes/Arc-Dark ] || [ -d /usr/local/share/themes/Arc-Dark ] && return 0
	os_pkg_install "meson sassc glib2 gdk-pixbuf2"
	arc_dir=$(mktemp -d "${TMPDIR:-/tmp}/layerdesk-arc.XXXXXX")
	fetch "https://github.com/jnsh/arc-theme/releases/download/$ARC_VERSION/arc-theme-$ARC_VERSION.tar.xz" "$arc_dir/arc.tar.xz"
	if [ "${DRY_RUN:-0}" != 1 ]; then
		echo "$ARC_SHA512  $arc_dir/arc.tar.xz" | sha512sum -c - >/dev/null || die "Arc theme tarball: sha512 mismatch"
		tar -xf "$arc_dir/arc.tar.xz" -C "$arc_dir"
		meson setup "$arc_dir/build" "$arc_dir/arc-theme-$ARC_VERSION" --prefix=/usr/local -Dthemes=gtk2,gtk3,gtk4 >/dev/null
		meson compile -C "$arc_dir/build" >/dev/null
		as_root meson install -C "$arc_dir/build" >/dev/null
		for t in /usr/local/share/themes/Arc*; do
			[ -d "$t" ] && record rootdir "$t"
		done
	fi
	rm -rf "$arc_dir"
}

os_enable_services() {
	as_root systemctl enable qemu-guest-agent || true
	as_root systemctl enable lightdm
	as_root systemctl set-default graphical.target
}

os_set_shell() { as_root usermod -s "$1" "$(id -un)"; }

# Void-only setup (PipeWire wiring); here the distro packages handle it.
os_desktop_configure() { :; }
