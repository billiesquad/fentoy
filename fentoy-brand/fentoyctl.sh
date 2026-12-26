#!/bin/sh
# fentoyctl - unified, modern command line entry point for the fentoy USB toolkit.
#
# fentoyctl is a friendly front-end for the classic Fentoy2Disk.sh / FentoyWeb.sh /
# FentoyPlugson.sh / FentoyVlnk.sh tools.  Existing scripts keep working, this
# simply gives you one memorable command with sub-commands, device discovery and
# a built-in health check ("doctor").

SELF="$0"
case "$SELF" in
    */*) ;;
    *) SELF=$(command -v "$SELF" 2>/dev/null || echo "$SELF") ;;
esac
SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$SELF")" 2>/dev/null && pwd)
[ -n "$SELF_DIR" ] && cd "$SELF_DIR" 2>/dev/null

GREEN='\033[1;32m'
YELLOW='\033[1;33m'
RED='\033[1;31m'
DIM='\033[2m'
OFF='\033[0m'
if [ ! -t 1 ] || [ "${NO_COLOR:-}" != "" ]; then
    GREEN=''; YELLOW=''; RED=''; DIM=''; OFF=''
fi

if [ -f ./fentoy/version ]; then
    FENTOY_VER=$(cat ./fentoy/version 2>/dev/null)
else
    FENTOY_VER="dev"
fi

detect_arch() {
    case "$(uname -m 2>/dev/null)" in
        aarch64|arm64) echo aarch64 ;;
        x86_64|amd64)  echo x86_64 ;;
        mips64*)       echo mips64el ;;
        *)             echo i386 ;;
    esac
}
TOOLDIR=$(detect_arch)

say()  { printf '%s\n' "$*"; }
ok()   { printf "${GREEN}[ ok ]${OFF} %s\n" "$*"; }
warn() { printf "${YELLOW}[warn]${OFF} %s\n" "$*"; }
err()  { printf "${RED}[fail]${OFF} %s\n" "$*" >&2; }

banner() {
    say ""
    say "${GREEN}  fentoy${OFF} ${DIM}modern multiboot USB${OFF}"
    say "  version ${FENTOY_VER}  |  ${TOOLDIR}"
    say ""
}

usage() {
    banner
    cat <<'EOF'
Usage:  sudo fentoyctl <command> [options]

Device commands
  install <dev> [opts]    Install fentoy to a disk (MBR by default)
  force-install <dev>     Re-install even if fentoy is already present
  update <dev>            Safely upgrade the fentoy install on a disk
  info <dev>              Show fentoy information stored on a disk
  devices                 List removable disks that can be used

Install options
  --gpt                   Use GPT partition style instead of MBR
  --non-destructive       Try non-destructive installation
  --reserve <MiB>         Preserve free space at the end of the disk
  --label <name>          Label of the first exFAT partition (default: Fentoy)
  --no-secure-boot        Disable Secure Boot support
  Any other Fentoy2Disk.sh option is passed through unchanged.

Tools
  webui [dev]             Start the browser-based fentoy installer
  plugson [dev]           Start the fentoy Plugson configuration server
  vlnk ...                Create / inspect .vlnk files
  gui                     Launch the native GUI (if available)
  persistent <file> ...   Create a persistence image
  extend <file> <MiB>     Extend a persistence image

Help & diagnostics
  doctor                  Check environment, package files and tools
  version                 Print version information
  about                   About fentoy
  help, --help, -h        Show this help

Examples
  sudo fentoyctl devices
  sudo fentoyctl install --gpt /dev/sdb
  sudo fentoyctl update /dev/sdb
  sudo fentoyctl info /dev/sdb
EOF
}

require_pkg() {
    if [ ! -f ./boot/boot.img ] && [ ! -d ./grub ]; then
        err "This looks like a source tree, not a release package."
        say "Run this command from an extracted fentoy release directory."
        exit 1
    fi
}

list_removable() {
    if command -v lsblk >/dev/null 2>&1; then
        lsblk -dn -o NAME,SIZE,TYPE,TRAN,RM,MODEL 2>/dev/null | \
            awk '$3 == "disk" && $5 == "1" { sub(/^.*MODEL */, ""); print $1, $2, $4, $0 }'
    elif [ -r /proc/partitions ]; then
        awk 'NR>2 && $3 > 0 { print $4 }' /proc/partitions 2>/dev/null | while read -r n; do
            case "$n" in sd[a-z]|vd[a-z]|hd[a-z]) echo "$n" ;; esac
        done
    fi
}

cmd_devices() {
    banner
    if ! command -v lsblk >/dev/null 2>&1; then
        warn "lsblk is not installed; falling back to a basic device list."
        say "Block devices in /proc/partitions:"
        list_removable | sed 's/^/  \/dev\//'
        return 0
    fi
    say "${GREEN}Removable disks${OFF} (RM=1). Double-check the device name before installing!"
    printf '  %-10s %-8s %-6s %s\n' DEVICE SIZE BUS MODEL
    n=0
    tmp=$(mktemp 2>/dev/null || echo /tmp/fentoy_devices.$$)
    lsblk -dn -o NAME,SIZE,TYPE,TRAN,RM,MODEL 2>/dev/null > "$tmp"
    while read -r name size type tran rm rest; do
        [ "$type" = "disk" ] || continue
        [ "$rm" = "1" ] || continue
        n=$((n + 1))
        printf '  %-10s %-8s %-6s %s\n' "/dev/$name" "$size" "${tran:--}" "$rest"
    done < "$tmp"
    rm -f "$tmp"
    if [ "$n" -eq 0 ]; then
        warn "No removable disk detected. Plug in a USB drive and try again."
    else
        say ""
        say "Use:  sudo fentoyctl install /dev/<device>"
    fi
}

open_native() {
    script="$1"
    shift
    [ -f "$script" ] || { err "$script not found in $SELF_DIR"; exit 1; }
    exec sh "$script" "$@"
}

cmd_device() {
    mode="$1"
    shift
    require_pkg
    opts=""
    dev=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --gpt)             opts="$opts -g" ;;
            --non-destructive) opts="$opts -n" ;;
            --no-secure-boot)  opts="$opts -S" ;;
            --reserve)
                [ $# -ge 2 ] || { err "--reserve needs a size in MiB"; exit 1; }
                opts="$opts -r $2"; shift ;;
            --label)
                [ $# -ge 2 ] || { err "--label needs a name"; exit 1; }
                opts="$opts -L $2"; shift ;;
            -h|--help)
                usage; exit 0 ;;
            /*) dev="$1" ;;
            *)  opts="$opts $1" ;;
        esac
        shift
    done

    if [ -z "$dev" ]; then
        err "No target device given."
        say "Run 'fentoyctl devices' to see candidate disks."
        exit 1
    fi
    if [ ! -b "$dev" ]; then
        err "$dev is not a block device."
        say "Pass the whole disk (for example /dev/sdb), not a partition."
        exit 1
    fi

    # Resolve /dev/disk/by-id/... style symlinks for the confirmation prompt only.
    real="$dev"
    if [ -L "$dev" ]; then
        real=$(readlink -f "$dev" 2>/dev/null || echo "$dev")
    fi
    sz=$(lsblk -dn -o SIZE "$real" 2>/dev/null | head -n 1)
    model=$(lsblk -dn -o MODEL "$real" 2>/dev/null | head -n 1)
    say ""
    say "  Target : ${YELLOW}${real}${OFF} ${DIM}${sz:-?} ${model:-}${OFF}"
    say "  Action : $mode"
    say ""

    case "$mode" in
        info)   open_native Fentoy2Disk.sh -l "$dev" ;;
        update) open_native Fentoy2Disk.sh -u "$dev" ;;
        install) open_native Fentoy2Disk.sh -i $opts "$dev" ;;
        force-install) open_native Fentoy2Disk.sh -I $opts "$dev" ;;
    esac
}

cmd_doctor() {
    banner
    rc=0
    if [ "$(id -u 2>/dev/null || echo 1)" = "0" ]; then
        ok "running with root privileges"
    else
        warn "not running as root - installing/updating disks needs sudo"
    fi
    say "  package   : $SELF_DIR"
    say "  version   : $FENTOY_VER"
    say "  platform  : $(uname -s 2>/dev/null) $(uname -m 2>/dev/null)"

    for f in ./boot/boot.img ./grub/grub.cfg ./tool/fentoy_lib.sh ./tool/FentoyWorker.sh; do
        if [ -e "$f" ]; then
            ok "found $f"
        elif [ "$f" = "./grub/grub.cfg" ] && [ -d ./grub ]; then
            ok "found ./grub"
        else
            err "missing $f"; rc=1
        fi
    done

    for c in parted tar xz; do
        if command -v "$c" >/dev/null 2>&1; then
            ok "command available: $c"
        else
            warn "command not found: $c (install it with your distro package manager)"
        fi
    done

    say ""
    say "Per-architecture binaries:"
    for d in i386 x86_64 aarch64 mips64el; do
        if [ -d "./tool/$d" ]; then
            have=$(ls "./tool/$d" 2>/dev/null | wc -l | tr -d ' ')
            ok "tool/$d ($have files)"
        else
            warn "tool/$d not present"
        fi
    done

    say ""
    say "USB devices:"
    n=$(list_removable | wc -l | tr -d ' ')
    if [ "$n" -gt 0 ]; then
        ok "$n removable disk(s) detected - run 'fentoyctl devices' for details"
    else
        warn "no removable disk detected"
    fi

    if [ -f ./tool/ENROLL_THIS_KEY_IN_MOKMANAGER.cer ]; then
        ok "Secure Boot MOK enrollment certificate bundled"
    else
        warn "MOK enrollment certificate not found in tool/"
    fi
    say ""
    if [ "$rc" -eq 0 ]; then
        say "${GREEN}fentoy looks healthy.${OFF}"
    else
        say "${RED}Some checks failed - this does not look like a complete release package.${OFF}"
    fi
    return "$rc"
}

cmd_about() {
    banner
    cat <<'EOF'
fentoy is a modern, friendly multiboot USB toolkit derived from Ventoy.
It boots ISO/WIM/IMG/VHD(x)/EFI files directly from the USB drive - no
extraction needed - and adds a refreshed emerald/lime look, a green web UI,
a unified CLI, and easier diagnostics.

  * install / update / inspect disks with one command: fentoyctl
  * browser installer:  fentoyctl webui
  * configuration GUI:  fentoyctl plugson
  * boot theme:         emerald & yellow glass theme (fentoy edition)

fentoy is free software, distributed under the GPLv3.
EOF
}

cmd_version() {
    say "fentoy $FENTOY_VER ($TOOLDIR)"
}

cmd_persistent() {
    open_native CreatePersistentImg.sh "$@"
}

cmd_extend() {
    open_native ExtendPersistentImg.sh "$@"
}

cmd_gui() {
    case "$TOOLDIR" in
        x86_64)  bit=x86_64 ;;
        aarch64) bit=aarch64 ;;
        mips64el) bit=mips64el ;;
        *)       bit=i386 ;;
    esac
    if [ -f "./tool/$bit/Fentoy2Disk.gtk3" ]; then
        exec "./tool/$bit/Fentoy2Disk.gtk3" "$@"
    elif [ -f "./tool/$bit/Fentoy2Disk.gtk2" ]; then
        exec "./tool/$bit/Fentoy2Disk.gtk2" "$@"
    elif [ -f "./tool/$bit/Fentoy2Disk.qt5" ]; then
        exec "./tool/$bit/Fentoy2Disk.qt5" "$@"
    elif [ -f "./FentoyGUI.$bit" ]; then
        open_native "FentoyGUI.$bit" "$@"
    else
        err "No native GUI found for this platform. Try 'fentoyctl webui' instead."
        exit 1
    fi
}

[ $# -gt 0 ] || { usage; exit 1; }

cmd="$1"
shift

case "$cmd" in
    install)       cmd_device install "$@" ;;
    force-install|reinstall) cmd_device force-install "$@" ;;
    update|upgrade) cmd_device update "$@" ;;
    info)          cmd_device info "$@" ;;
    devices|list|ls) cmd_devices "$@" ;;
    doctor|check)  cmd_doctor "$@" ;;
    webui|web)     open_native FentoyWeb.sh "$@" ;;
    plugson|config) open_native FentoyPlugson.sh "$@" ;;
    vlnk)          open_native FentoyVlnk.sh "$@" ;;
    gui)           cmd_gui "$@" ;;
    persistent)    cmd_persistent "$@" ;;
    extend)        cmd_extend "$@" ;;
    version|-V|--version) cmd_version ;;
    about)         cmd_about ;;
    help|-h|--help) usage ;;
    *)
        err "Unknown command: $cmd"
        usage
        exit 1
        ;;
esac
