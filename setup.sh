#!/bin/sh
# layerdesk: local engine. Run as your normal user; it escalates with sudo/doas when needed.
#   ./setup.sh                    # all layers
#   ./setup.sh --only core        # a single layer (core | desktop)
#   ./setup.sh --dry-run          # print what would be done
#   ./setup.sh --uninstall        # undo a previous install, restore what it moved aside (asks first)
#   ./setup.sh --backup | --no-backup   # force / skip the tarball of your existing configs
#                                 (default: made on the first install only)
set -eu

ROOT=$(cd "$(dirname "$0")" && pwd)
export ROOT
# shellcheck source=lib/common.sh
. "$ROOT/lib/common.sh"

usage() {
	sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'
	exit "${1:-0}"
}

LAYERS="core desktop"
DRY_RUN=0
UNINSTALL=0
ASSUME_YES=0
BACKUP=auto
while [ $# -gt 0 ]; do
	case "$1" in
	--only)
		[ $# -ge 2 ] || usage 1
		LAYERS=$2
		shift 2
		;;
	--dry-run)
		DRY_RUN=1
		shift
		;;
	--uninstall)
		UNINSTALL=1
		shift
		;;
	--yes)
		ASSUME_YES=1
		shift
		;;
	--backup)
		BACKUP=1
		shift
		;;
	--no-backup)
		BACKUP=0
		shift
		;;
	-h | --help) usage 0 ;;
	*)
		warn "unknown argument: $1"
		usage 1
		;;
	esac
done
export DRY_RUN ASSUME_YES

[ "$(id -u)" -ne 0 ] || die "run as your normal user, not root (dotfiles go to \$HOME)"

OS=$(detect_os)
[ -f "$ROOT/os/$OS.sh" ] || die "OS '$OS' is not supported yet"
log "OS: $OS ($(uname -m))$(is_vm && echo ', VM')"
# shellcheck source=/dev/null
. "$ROOT/os/$OS.sh"

if [ "$UNINSTALL" = 1 ]; then
	# shellcheck source=lib/uninstall.sh
	. "$ROOT/lib/uninstall.sh"
	uninstall_all
	exit 0
fi

# Your existing configs, once, before the first change (an update run has a manifest already).
if [ "$BACKUP" = auto ]; then
	if [ -f "$MANIFEST" ]; then BACKUP=0; else BACKUP=1; fi
fi
[ "$BACKUP" = 1 ] && make_backup

for layer in $LAYERS; do
	[ -f "$ROOT/layers/$layer.sh" ] || die "unknown layer: $layer"
	# shellcheck source=/dev/null
	. "$ROOT/layers/$layer.sh"
	log "layer: $layer"
	"layer_$layer"
done

log "done. Backups (if any) are next to the originals with suffix $BACKUP_SUFFIX"
case " $LAYERS " in
*" desktop "*)
	if [ "${DESKTOP_INSTALLED:-0}" = 1 ]; then
		log "reboot now (required the first time: the login screen needs it) and pick 'Xfce Session'"
	fi
	;;
esac
