# shellcheck shell=sh
# Shared helpers. POSIX sh only: no bash on stock FreeBSD, and Void's /bin/sh is dash.

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die() {
	printf '\033[1;31mxx\033[0m %s\n' "$*" >&2
	exit 1
}
have() { command -v "$1" >/dev/null 2>&1; }

# Run a command, or only print it with --dry-run.
run() {
	if [ "${DRY_RUN:-0}" = 1 ]; then
		printf '[dry-run] %s\n' "$*"
	else
		"$@"
	fi
}

# Run as root via sudo or doas (FreeBSD). setup.sh itself refuses to run as root.
as_root() {
	if [ "$(id -u)" -eq 0 ]; then
		run "$@"
	elif have sudo; then
		run sudo "$@"
	elif have doas; then
		run doas "$@"
	else
		die "need sudo or doas to run: $*"
	fi
}

# Everything setup.sh changes outside the repo is recorded here, one tab-separated line each, so
# --uninstall can undo it (newest first). Kinds: link copy seed backup restore rootfile rootdir shell file.
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/layerdesk"
MANIFEST="$STATE_DIR/manifest"

record() {
	[ "${DRY_RUN:-0}" = 1 ] && return 0
	mkdir -p "$STATE_DIR"
	printf '%s\t%s\t%s\n' "$1" "$2" "${3:-}" >>"$MANIFEST"
}

# A backup name for $1 that does not exist yet (two backups of one path in the same second
# must never overwrite each other: the first one is the user's original).
backup_name() {
	b="$1$BACKUP_SUFFIX"
	n=0
	while [ -e "$b" ] || [ -L "$b" ]; do
		n=$((n + 1))
		b="$1$BACKUP_SUFFIX.$n"
	done
	printf '%s' "$b"
}

# Write stdin to a root-owned file. Same content: nothing happens. An existing different file is
# copied aside first (and recorded), so --uninstall can put it back; a new one is recorded as
# "remove on uninstall".
write_root_file() {
	if [ "${DRY_RUN:-0}" = 1 ]; then
		printf '[dry-run] write %s:\n' "$1"
		sed 's/^/    /'
		return 0
	fi
	wtmp=$(mktemp "${TMPDIR:-/tmp}/layerdesk-rootfile.XXXXXX")
	cat >"$wtmp"
	if [ -f "$1" ] && cmp -s "$wtmp" "$1"; then
		rm -f "$wtmp"
		return 0
	fi
	if [ -e "$1" ] || [ -L "$1" ]; then
		wbak=$(backup_name "$1")
		as_root cp -p "$1" "$wbak"
		record rootfile "$1" "$wbak"
	else
		record rootfile "$1" ""
	fi
	as_root tee "$1" <"$wtmp" >/dev/null
	rm -f "$wtmp"
}

# Call BEFORE something else (xdg-settings, a tool) edits a file of yours in place: copies it
# aside once and records it so --uninstall puts the original content back. A file that does not
# exist yet is recorded as "remove on uninstall". Only the first call per path counts.
snapshot_user_file() {
	[ "${DRY_RUN:-0}" = 1 ] && return 0
	grep -qF "$(printf '\t%s\t' "$1")" "$MANIFEST" 2>/dev/null && return 0
	if [ -e "$1" ]; then
		sbak=$(backup_name "$1")
		cp -p "$1" "$sbak"
		record restore "$1" "$sbak"
	else
		record file "$1"
	fi
}

# Symlink target -> path as root (idempotent, recorded).
root_link() {
	if [ -L "$2" ] && [ "$(readlink "$2")" = "$1" ]; then
		return 0
	fi
	as_root ln -sf "$1" "$2"
	record rootfile "$2" ""
}

# Prints one of: ubuntu arch fedora void freebsd macos unsupported
detect_os() {
	case "$(uname -s)" in
	Linux)
		[ -r /etc/os-release ] || {
			echo unsupported
			return
		}
		# shellcheck disable=SC1091
		. /etc/os-release
		case "${ID:-}" in
		ubuntu | debian) echo ubuntu ;;
		arch | archarm) echo arch ;;
		fedora) echo fedora ;;
		void) echo void ;;
		*)
			case " ${ID_LIKE:-} " in
			*" ubuntu "* | *" debian "*) echo ubuntu ;;
			*" arch "*) echo arch ;;
			*" fedora "*) echo fedora ;;
			*) echo unsupported ;;
			esac
			;;
		esac
		;;
	FreeBSD) echo freebsd ;;
	Darwin) echo macos ;;
	*) echo unsupported ;;
	esac
}

# Release-asset style arch names: amd64 / arm64.
detect_arch() {
	case "$(uname -m)" in
	x86_64 | amd64) echo amd64 ;;
	aarch64 | arm64) echo arm64 ;;
	*) die "unsupported CPU architecture: $(uname -m)" ;;
	esac
}

is_vm() {
	if have systemd-detect-virt; then
		systemd-detect-virt -q --vm
	elif [ -r /sys/class/dmi/id/sys_vendor ]; then
		grep -qiE 'qemu|kvm|vmware|virtualbox|xen|microsoft' /sys/class/dmi/id/sys_vendor
	elif have sysctl && [ "$(sysctl -n kern.vm_guest 2>/dev/null)" != "" ]; then
		[ "$(sysctl -n kern.vm_guest)" != none ]
	else
		return 1
	fi
}

sha256_of() {
	if have sha256sum; then
		sha256sum "$1" | cut -d' ' -f1
	elif have shasum; then
		shasum -a 256 "$1" | cut -d' ' -f1
	else
		sha256 -q "$1"
	fi
}

BACKUP_SUFFIX=".layerdesk-bak.$(date +%Y%m%d%H%M%S)"

# Move an existing file aside before replacing it. Never deletes anything.
backup_path() {
	if [ -e "$1" ] || [ -L "$1" ]; then
		bak=$(backup_name "$1")
		run mv "$1" "$bak"
		record backup "$1" "$bak"
		if [ "${DRY_RUN:-0}" = 1 ]; then
			log "would back up $1 -> $bak"
		else
			log "backed up $1 -> $bak"
		fi
	fi
}

# Symlink src -> dst; idempotent; backs up whatever was there.
link_file() {
	src=$1
	dst=$2
	if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
		return 0
	fi
	backup_path "$dst"
	run mkdir -p "$(dirname "$dst")"
	run ln -s "$src" "$dst"
	record link "$dst" "$src"
}

# Copy src -> dst (for files programs rewrite in place, e.g. xfconf XML,
# which would replace a symlink with a regular file anyway).
copy_file() {
	src=$1
	dst=$2
	if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
		return 0
	fi
	backup_path "$dst"
	run mkdir -p "$(dirname "$dst")"
	run cp "$src" "$dst"
	record copy "$dst"
}

# Symlink every file under $1 into $HOME at the same relative path, then prune our stale links.
link_tree() {
	tree=$1
	[ -d "$tree" ] || return 0
	(cd "$tree" && find . -type f) | sed 's|^\./||' | while IFS= read -r rel; do
		link_file "$tree/$rel" "$HOME/$rel"
	done
	prune_stale_links "$tree"
}

# Copy src -> dst ONCE, then it is the user's file: delete it, edit it, and updates never bring it
# back or overwrite it (used for defaults meant to be changed, e.g. the web apps). The manifest
# remembers that it was seeded, even after the user deletes it. The checksum is recorded so
# --uninstall removes it only while it is still unchanged.
seed_file() {
	src=$1
	dst=$2
	if [ -e "$dst" ] || [ -L "$dst" ]; then
		return 0 # something is there already: it is the user's, leave it alone and unrecorded
	fi
	if [ -f "$MANIFEST" ] && awk -F '\t' -v d="$dst" '$1 == "seed" && $2 == d { f = 1 } END { exit !f }' "$MANIFEST"; then
		return 0 # seeded before and since removed on purpose
	fi
	run mkdir -p "$(dirname "$dst")"
	run cp "$src" "$dst"
	if [ "${DRY_RUN:-0}" != 1 ]; then
		record seed "$dst" "$(sha256_of "$dst")"
	fi
	return 0
}

# seed_file every file under $1 into $HOME at the same relative path.
seed_tree() {
	tree=$1
	[ -d "$tree" ] || return 0
	(cd "$tree" && find . -type f) | sed 's|^\./||' | while IFS= read -r rel; do
		seed_file "$tree/$rel" "$HOME/$rel"
	done
	return 0
}

# Remove links left by files that were deleted from the tree (e.g. an old theme file). Only in
# the $HOME dirs that mirror the tree, not recursively, and only links that point INTO the tree
# and are broken: the user's own links and files are never touched.
prune_stale_links() {
	tree=$1
	(cd "$tree" && find . -type d) | sed 's|^\./||; s|^\.$||' | while IFS= read -r rel; do
		dir="$HOME${rel:+/$rel}"
		[ -d "$dir" ] || continue
		for l in "$dir"/* "$dir"/.[!.]*; do
			# a broken link only: skip anything that is not a link, or whose target exists
			if [ ! -L "$l" ] || [ -e "$l" ]; then
				continue
			fi
			case $(readlink "$l") in
			"$tree"/*)
				log "removing stale link $l"
				run rm -f "$l"
				;;
			esac
		done
	done
}

# Download a URL to a file, with retries.
fetch() {
	run curl -fsSL --retry 3 --proto '=https' --tlsv1.2 -o "$2" "$1"
}

# One tarball of every existing file/dir setup.sh is about to replace (your own XFCE, i3, shell
# configs...), written once to $HOME on the first install. A safety net on top of the per-file
# ".layerdesk-bak.*" copies. Our own links are skipped. Skip it with --no-backup, force it with --backup.
make_backup() {
	list=$(mktemp "${TMPDIR:-/tmp}/layerdesk-backup-list.XXXXXX")
	{
		# whole dirs that XFCE and i3 rewrite
		for rel in .config/xfce4 .config/i3 .cache/sessions; do echo "$rel"; done
		# every file our trees would put into $HOME
		for tree in "$ROOT"/dotfiles/*; do
			if [ -d "$tree" ]; then (cd "$tree" && find . -type f | sed 's|^\./||'); fi
		done
		for f in "$ROOT"/fonts/*/*.ttf; do
			if [ -f "$f" ]; then echo ".local/share/fonts/layerdesk/$(basename "$f")"; fi
		done
	} | sort -u | while IFS= read -r rel; do
		p="$HOME/$rel"
		if [ -L "$p" ]; then
			case $(readlink "$p") in "$ROOT"/* | */layerdesk/*) continue ;; esac
		fi
		if [ -e "$p" ] || [ -L "$p" ]; then echo "$rel"; fi
	done >"$list.found"
	if [ ! -s "$list.found" ]; then
		log "nothing of yours to back up"
		rm -f "$list" "$list.found"
		return 0
	fi
	out="$HOME/layerdesk-backup-$(date +%Y%m%d%H%M%S).tar.gz"
	if [ "${DRY_RUN:-0}" = 1 ]; then
		log "[dry-run] would back up $(wc -l <"$list.found" | tr -d ' ') existing paths to $out"
	else
		(umask 077 && tar -czf "$out" -C "$HOME" -T "$list.found" 2>/dev/null) || warn "backup tarball had warnings"
		log "backup of your existing config: $out ($(wc -l <"$list.found" | tr -d ' ') paths)"
	fi
	rm -f "$list" "$list.found"
}
