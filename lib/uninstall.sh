# shellcheck shell=sh
# setup.sh --uninstall: undo what the installs recorded in the manifest, newest change first.
#
# Undone: our symlinks and copied files (removed; seeded defaults only if unchanged), files we moved aside (put back), root-owned
# files we wrote or linked (removed, or the original restored), the login shell, the default
# browser, the mise binary if we installed it.
# NOT touched, on purpose (they may predate us or be used by other things): installed packages,
# enabled services/display manager, mise's downloaded tools (~/.local/share/mise), this folder.

# Remove empty parent dirs of a path we deleted, never going up into the usual top-level dirs.
prune_empty_parents() {
	d=$(dirname "$1")
	while :; do
		case $d in
		"$HOME" | "$HOME/.config" | "$HOME/.local" | "$HOME/.local/share" | "$HOME/.local/bin" | "$HOME/.local/state" | "$HOME/.cache" | / | .) break ;;
		esac
		rmdir "$d" 2>/dev/null || break
		d=$(dirname "$d")
	done
}

# act <description> <command...>: list it (show mode) or do it (apply mode).
act() {
	d=$1
	shift
	if [ "$UN_MODE" = show ]; then
		printf '  - %s\n' "$d"
	else
		"$@" || warn "failed: $d"
	fi
}

# Walk the manifest newest-first. UN_MODE = show | apply.
uninstall_walk() {
	tab=$(printf '\t')
	awk '{ a[NR] = $0 } END { for (i = NR; i >= 1; i--) print a[i] }' "$MANIFEST" |
		while IFS="$tab" read -r kind a b; do
			case $kind in
			link)
				if [ -L "$a" ] && [ "$(readlink "$a")" = "$b" ]; then
					act "remove link $a" rm -f "$a"
					if [ "$UN_MODE" = apply ]; then prune_empty_parents "$a"; fi
				fi
				;;
			copy | file)
				if [ -e "$a" ] || [ -L "$a" ]; then
					act "remove $a" rm -f "$a"
					if [ "$UN_MODE" = apply ]; then prune_empty_parents "$a"; fi
				fi
				;;
			seed)
				# a default we copied once: remove it only while the user has not changed it
				if [ -f "$a" ]; then
					if [ "$(sha256_of "$a")" = "$b" ]; then
						act "remove $a" rm -f "$a"
						if [ "$UN_MODE" = apply ]; then prune_empty_parents "$a"; fi
					else
						act "keep $a (you changed it)" true
					fi
				fi
				;;
			backup)
				if [ -e "$b" ] || [ -L "$b" ]; then
					# in show mode our link/copy at $a is still there (it is removed by the newer
					# entry that was just listed), so only apply mode can tell a real conflict
					if [ "$UN_MODE" = apply ] && { [ -e "$a" ] || [ -L "$a" ]; }; then
						act "keep $b (something else is at $a now)" true
					else
						act "restore $a from $b" mv "$b" "$a"
					fi
				fi
				;;
			rootfile)
				if [ -n "$b" ] && { [ -e "$b" ] || [ -L "$b" ]; }; then
					act "restore $a (as root)" as_root mv "$b" "$a"
				elif [ -e "$a" ] || [ -L "$a" ]; then
					act "remove $a (as root)" as_root rm -f "$a"
					if [ "$UN_MODE" = apply ]; then as_root rmdir "$(dirname "$a")" 2>/dev/null || true; fi
				fi
				;;
			rootdir)
				# only ever our own theme dirs: never a free-form rm -rf as root
				case $a in
				/usr/local/share/themes/Arc*)
					if [ -d "$a" ]; then act "remove $a (as root)" as_root rm -rf "$a"; fi
					;;
				esac
				;;
			shell)
				if [ -n "$a" ] && [ -x "$a" ]; then act "login shell back to $a" os_set_shell "$a"; fi
				;;
			restore)
				if [ -e "$b" ]; then act "put back your original $a" mv "$b" "$a"; fi
				;;
			esac
		done
	return 0 # a loop's status is its last command's: never let a skipped "if" abort under set -e
}

# layerdesk-theme-mode writes these at run time (not through the manifest): the panel css, and one
# @import line in the user's gtk.css. Remove the css and only OUR line; drop gtk.css only when nothing else is in it.
uninstall_runtime_css() {
	css_dir="$HOME/.config/gtk-3.0"
	rm -f "$css_dir/layerdesk-panel.css"
	if [ -f "$css_dir/gtk.css" ] && grep -q 'layerdesk-panel.css' "$css_dir/gtk.css"; then
		css_tmp=$(mktemp "${TMPDIR:-/tmp}/layerdesk-gtkcss.XXXXXX")
		grep -v 'layerdesk-panel.css' "$css_dir/gtk.css" >"$css_tmp" || true
		if grep -q '[^[:space:]]' "$css_tmp"; then
			cat "$css_tmp" >"$css_dir/gtk.css"
		else
			rm -f "$css_dir/gtk.css"
		fi
		rm -f "$css_tmp"
	fi
	rmdir "$css_dir" 2>/dev/null || true
}

uninstall_all() {
	[ -f "$MANIFEST" ] || die "nothing to uninstall: no record of an install at $MANIFEST"
	log "uninstall: this undoes the changes recorded in $MANIFEST, newest first:"
	UN_MODE=show
	uninstall_walk
	if [ "${DRY_RUN:-0}" = 1 ]; then
		log "dry run: nothing was changed"
		return 0
	fi
	if [ "${ASSUME_YES:-0}" != 1 ]; then
		printf 'Proceed? [y/N] ' >&2
		read -r ans </dev/tty || ans=n
		case $ans in y | Y) ;; *) die "aborted, nothing changed" ;; esac
	fi
	UN_MODE=apply
	uninstall_walk
	uninstall_runtime_css
	rm -f "$MANIFEST"
	rmdir "$STATE_DIR" 2>/dev/null || true
	log "uninstalled. Left in place on purpose:"
	log "  - installed packages and enabled services (lightdm etc.): remove them with your package manager if you want"
	log "  - mise's downloaded tools in ~/.local/share/mise"
	log "  - this folder ($ROOT) and any backup tarball in \$HOME (layerdesk-backup-*.tar.gz)"
	log "log out and back in so your desktop session picks up the restored configs."
}
