# shellcheck shell=sh disable=SC2034
# tomorrow-blue: matches the Emacs theme sanityinc-tomorrow-blue (color-theme-sanityinc-tomorrow).
# Sourced by layerdesk-theme-mode and layerdesk-rofi. No blue GTK theme ships with Void: Arc-Dark is the closest.
GTK_THEME="Arc-Dark"
ICON_THEME="Papirus-Dark"
ROFI_THEME="$HOME/.config/rofi/themes/layerdesk-tomorrow-blue.rasi"
# Generated from this theme's palette (wallpapers/gen.py); set WALLPAPER= to use your own.
WALLPAPER="$HOME/.config/layerdesk/wallpapers/tomorrow-blue.png"
TERM_FG="#ffffff"
TERM_BG="#002451"
# Tomorrow Night Blue: black, red, green, yellow, blue, purple, aqua, white; bright black = comment
# (#7285b7), bright yellow = orange (#ffc58f), other brights repeat the normals (the palette has no more).
# Arc-Dark's panel is grey: paint it Tomorrow's current-line blue (layerdesk-theme-mode writes this to
# ~/.config/gtk-3.0/layerdesk-panel.css). Themes without PANEL_CSS get the GTK theme's panel.
PANEL_CSS='.xfce4-panel.panel { background-color: #00346e; }
.xfce4-panel.panel label { color: #ffffff; }'
TERM_PALETTE="#000000;#ff9da4;#d1f1a9;#ffeead;#bbdaff;#ebbbff;#99ffff;#ffffff;#7285b7;#ff9da4;#d1f1a9;#ffc58f;#bbdaff;#ebbbff;#99ffff;#ffffff"
