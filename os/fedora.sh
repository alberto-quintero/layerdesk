# shellcheck shell=sh disable=SC2034
# Fedora. XFCE comes from the comps group (os_desktop_prepare).

PKGS_CORE="zsh git curl unzip fontconfig emacs
  zsh-autosuggestions zsh-syntax-highlighting qemu-guest-agent"

PKGS_DESKTOP="xfce4-terminal lightdm lightdm-gtk i3 rofi picom feh
  arc-theme papirus-icon-theme xdg-user-dirs chromium xdg-utils
  pipewire pipewire-pulseaudio pipewire-alsa wireplumber pavucontrol
  xfce4-pulseaudio-plugin xfce4-battery-plugin xfce4-screenshooter
  zathura zathura-pdf-mupdf xarchiver thunar-archive-plugin"

os_pkg_update() { as_root dnf -y -q upgrade --refresh; }

# shellcheck disable=SC2086,SC2048 # package lists are meant to word-split
os_pkg_install() { as_root dnf -y -q install $*; }

os_desktop_prepare() {
	# TODO(verify on VM): group id under dnf5 on the current Fedora release.
	as_root dnf -y -q group install xfce-desktop
}

os_enable_services() {
	as_root systemctl enable qemu-guest-agent || true
	as_root systemctl enable lightdm
	as_root systemctl set-default graphical.target
}

os_set_shell() { as_root usermod -s "$1" "$(id -un)"; }

# Void-only setup (PipeWire wiring); here the distro packages handle it.
os_desktop_configure() { :; }
