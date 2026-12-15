# shellcheck shell=sh disable=SC2034
# standard-dark: matches the Emacs theme al-standard-dark (black/white, standard-themes colours).
# The default theme. Sourced by layerdesk-theme-mode and layerdesk-rofi.
GTK_THEME="Arc-Dark"
ICON_THEME="Papirus-Dark"
ROFI_THEME="$HOME/.config/rofi/themes/layerdesk-standard-dark.rasi"
# Generated from this theme's palette (wallpapers/gen.py); set WALLPAPER= to use your own.
WALLPAPER="$HOME/.config/layerdesk/wallpapers/standard-dark.png"
# Arc-Dark draws panel text grey (#bac3cf): make it white (workspaces, clock).
PANEL_CSS='.xfce4-panel.panel label { color: #ffffff; }'
TERM_FG="#ffffff"
TERM_BG="#000000"
# ansi-color-* faces of al-standard-dark: 8 normal, then 8 bright (gray65 = #a6a6a6, gray35 = #595959)
TERM_PALETTE="#000000;#ff6f60;#44cc44;#eedd82;#87ceff;#df8faf;#00ffff;#a6a6a6;#595959;#ff7f24;#98fb98;#fec43f;#80aaff;#ce82ff;#7fffd4;#ffffff"
