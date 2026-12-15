# shellcheck shell=sh
# core: shell + CLI tooling + fonts. Portable layer (Linux now; FreeBSD/macOS later).
#
# Split of responsibilities:
#   - OS package manager: things integrated with the system (zsh + plugins, emacs, git, fonts tooling).
#   - mise: dev CLIs with versions I want to control (terraform, aws-cli, starship, opencode).
#     Versions are pinned in dotfiles/core/.config/mise/config.toml (a symlink into this repo,
#     so `mise use -g tool@x` / `mise up --bump` show up as a git diff).

BIN_DIR="$HOME/.local/bin"
export PATH="$BIN_DIR:$PATH"

# mise itself. Later updates: `mise self-update`, then bump this pin.
MISE_VERSION=${MISE_VERSION:-2026.12.7}

# Set LAYERDESK_UPDATE=1 to re-install mise even if present.
LAYERDESK_UPDATE=${LAYERDESK_UPDATE:-0}

# Official installer (verifies the tarball against the release's SHASUMS256.txt), pinned version,
# installed user-level into ~/.local/bin.
install_mise() {
	if have mise && [ "$LAYERDESK_UPDATE" != 1 ]; then return 0; fi
	log "mise $MISE_VERSION -> $BIN_DIR/mise"
	[ "$DRY_RUN" = 1 ] && return 0
	record file "$BIN_DIR/mise" # we installed it: --uninstall removes it (tools stay)
	mkdir -p "$BIN_DIR"
	t=$(mktemp -d "${TMPDIR:-/tmp}/layerdesk.XXXXXX")
	fetch https://mise.run "$t/mise-install.sh"
	MISE_VERSION="$MISE_VERSION" MISE_INSTALL_PATH="$BIN_DIR/mise" sh "$t/mise-install.sh"
	rm -rf "$t"
}

# Install every tool pinned in ~/.config/mise/config.toml (linked from the repo by link_tree).
install_mise_tools() {
	log "mise tools: $(sed -n 's/^"\{0,1\}\([a-z0-9:-]*\)"\{0,1\} *= *"\(.*\)"/\1@\2/p' "$ROOT/dotfiles/core/.config/mise/config.toml" | tr '\n' ' ')"
	run "$BIN_DIR/mise" install --yes
}

install_fonts() {
	if [ "$(uname -s)" = Darwin ]; then
		dest="$HOME/Library/Fonts"
	else
		dest="$HOME/.local/share/fonts/layerdesk"
	fi
	log "fonts -> $dest"
	find "$ROOT/fonts" -name '*.ttf' | while IFS= read -r f; do
		copy_file "$f" "$dest/$(basename "$f")"
	done
	if [ "$(uname -s)" != Darwin ]; then
		# Nerd Font symbols as a fontconfig fallback: any font gets the glyphs starship uses.
		link_file "$ROOT/fonts/NerdFontsSymbols/10-nerd-font-symbols.conf" \
			"$HOME/.config/fontconfig/conf.d/10-nerd-font-symbols.conf"
		run fc-cache -f "$dest" >/dev/null
	fi
}

set_login_shell() {
	if ! zsh_path=$(command -v zsh); then
		# a dry run on a fresh system never installed it: say what would happen instead of dying
		if [ "${DRY_RUN:-0}" = 1 ]; then
			log "login shell: would be set to zsh once it is installed"
			return 0
		fi
		die "zsh not installed"
	fi
	current=$(getent passwd "$(id -un)" 2>/dev/null | cut -d: -f7)
	[ "$current" = "$zsh_path" ] && return 0
	log "login shell: $current -> $zsh_path"
	[ "${DRY_RUN:-0}" = 1 ] || record shell "$current"
	os_set_shell "$zsh_path"
}

layer_core() {
	os_pkg_update
	os_pkg_install "$PKGS_CORE"
	install_mise
	install_fonts
	link_tree "$ROOT/dotfiles/core"
	install_mise_tools
	set_login_shell
}
