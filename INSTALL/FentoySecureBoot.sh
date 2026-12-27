#!/bin/sh
# Fentoy Secure Boot helper.
#
# Fentoy boots on Secure Boot systems through the Microsoft-signed Rocky Linux
# shim (EFI/BOOT/BOOTX64.EFI / BOOTIA32.EFI). The shim only accepts the Fentoy
# GRUB and the Fentoy EFI loaders when they are signed by a key in the firmware
# db or in the Machine Owner Key (MOK) list. This helper creates a personal
# signing key, signs the Fentoy EFI files on a Fentoy USB disk (or in a mounted
# directory) and enrolls the public key with mokutil.
#
# Usage: see "FentoySecureBoot.sh help"
set -u

KEY_NAME="fentoy-SB"
SB_DIR_DEFAULT=".config/fentoy/secureboot"

say() { printf '%s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

user_home() {
    if [ -n "${FENTOY_SB_DIR:-}" ]; then
        dirname "$FENTOY_SB_DIR"
        return
    fi
    if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ]; then
        h=$(getent passwd "$SUDO_USER" 2>/dev/null | cut -d: -f6)
        if [ -n "$h" ]; then printf '%s\n' "$h"; return; fi
    fi
    printf '%s\n' "$HOME"
}

sb_dir() {
    if [ -n "${FENTOY_SB_DIR:-}" ]; then printf '%s\n' "$FENTOY_SB_DIR"; return; fi
    printf '%s/%s\n' "$(user_home)" "$SB_DIR_DEFAULT"
}

need_cmd() {
    command -v "$1" >/dev/null 2>&1 || die "required command not found: $1${2:+ ($2)}"
}

# EFI files on the Fentoy disk that must be signed by the user key.
# The shim (BOOTX64.EFI, BOOTIA32.EFI), MokManager (mmx64.efi, mmia32.efi) and
# fbx64.efi are already signed by their vendor / Microsoft and must NOT be re-signed.
SIGN_FILES="
EFI/BOOT/grubx64_real.efi
EFI/BOOT/grubia32_real.efi
EFI/BOOT/grubia32.efi
fentoy/iso9660_x64.efi
fentoy/iso9660_ia32.efi
fentoy/iso9660_aa64.efi
fentoy/udf_x64.efi
fentoy/udf_ia32.efi
fentoy/udf_aa64.efi
fentoy/fentoy_x64.efi
fentoy/fentoy_ia32.efi
fentoy/fentoy_aa64.efi
fentoy/fentoyutil_x64.efi
fentoy/fentoyutil_ia32.efi
fentoy/fentoyutil_aa64.efi
fentoy/wimboot.x86_64.xz
fentoy/wimboot.i386.efi.xz
"

cmd_keygen() {
    out=$(sb_dir)
    force=0
    while [ $# -gt 0 ]; do
        case "$1" in
            --out|-o) shift; out=${1:-}; [ -n "$out" ] || die "--out needs a directory" ;;
            --force|-f) force=1 ;;
            *) die "unknown keygen option: $1" ;;
        esac
        shift
    done
    need_cmd openssl
    key="$out/$KEY_NAME.key"
    crt="$out/$KEY_NAME.crt"
    cer="$out/$KEY_NAME.cer"
    if [ -f "$key" ] && [ "$force" != "1" ]; then
        die "key already exists: $key (use --force to replace it)"
    fi
    mkdir -p "$out" || die "cannot create $out"
    chmod 700 "$out" 2>/dev/null
    umask 077
    openssl req -new -x509 -newkey rsa:2048 -nodes -sha256 -days 3650 \
        -keyout "$key" -out "$crt" \
        -subj "/CN=Fentoy Secure Boot $(date +%Y)/" >/dev/null 2>&1 || die "openssl key generation failed"
    openssl x509 -in "$crt" -outform DER -out "$cer" || die "openssl x509 failed"
    chmod 600 "$key" 2>/dev/null
    say "Signing key created in $out"
    say "  private key : $key (keep it private, chmod 600)"
    say "  certificate : $crt"
    say "  DER (MOK)   : $cer"
    say ""
    say "Next steps:"
    say "  1. sudo sh FentoySecureBoot.sh sign --disk /dev/sdX   (or --dir /media/usb)"
    say "  2. sudo sh FentoySecureBoot.sh enroll                 (imports $cer with mokutil)"
    say "  3. Reboot, choose Enroll MOK in the blue MokManager screen, then reboot again."
}

resolve_part() {
    dev=$1
    [ -b "$dev" ] || die "not a block device: $dev"
    base=$(basename "$dev")
    if [ -f "/sys/class/block/$base/partition" ]; then
        printf '%s\n' "$dev"
        return
    fi
    if [ -b "${dev}2" ]; then printf '%s\n' "${dev}2"; return; fi
    if [ -b "${dev}p2" ]; then printf '%s\n' "${dev}p2"; return; fi
    die "cannot find partition 2 of $dev (pass the partition directly, e.g. ${dev}2)"
}

sign_one() {
    root=$1
    rel=$2
    key=$3
    crt=$4
    dry=$5
    f="$root/$rel"
    if [ ! -f "$f" ]; then
        say "  skip   $rel (not present)"
        return 0
    fi
    if [ "$dry" = "1" ]; then
        say "  would sign $rel"
        return 0
    fi
    tmp="${f}.fentoy-sb.tmp"
    case "$rel" in
        *.xz)
            xz -dc "$f" > "${tmp}" || { say "  FAIL   $rel (xz decompress)"; return 1; }
            sbsign --key "$key" --cert "$crt" --output "${tmp}.signed" "${tmp}" >/dev/null 2>&1 || { rm -f "$tmp" "${tmp}.signed"; say "  FAIL   $rel (sbsign)"; return 1; }
            xz --check=crc32 -c "${tmp}.signed" > "$f" || { rm -f "$tmp" "${tmp}.signed"; say "  FAIL   $rel (xz compress)"; return 1; }
            rm -f "$tmp" "${tmp}.signed"
            say "  signed $rel"
            ;;
        *)
            sbsign --key "$key" --cert "$crt" --output "${tmp}.signed" "$f" >/dev/null 2>&1 || { rm -f "${tmp}.signed"; say "  FAIL   $rel (sbsign)"; return 1; }
            mv -f "${tmp}.signed" "$f" || { say "  FAIL   $rel (write)"; return 1; }
            say "  signed $rel"
            ;;
    esac
    return 0
}

verify_one() {
    root=$1
    rel=$2
    crt=$3
    f="$root/$rel"
    if [ ! -f "$f" ]; then
        say "  skip    $rel (not present)"
        return 0
    fi
    tmp=""
    case "$rel" in
        *.xz)
            tmp=$(mktemp 2>/dev/null || printf '/tmp/fentoy-sb-verify.%s' "$$")
            xz -dc "$f" > "$tmp" 2>/dev/null || { say "  FAIL    $rel (xz decompress)"; rm -f "$tmp"; return 1; }
            if sbverify --cert "$crt" "$tmp" >/dev/null 2>&1; then
                say "  verified $rel"
                rm -f "$tmp"
                return 0
            fi
            say "  NOT SIGNED $rel"
            rm -f "$tmp"
            return 1
            ;;
        *)
            if sbverify --cert "$crt" "$f" >/dev/null 2>&1; then
                say "  verified $rel"
                return 0
            fi
            say "  NOT SIGNED $rel"
            return 1
            ;;
    esac
}

cmd_sign() {
    disk=""
    dir=""
    keydir=$(sb_dir)
    dry=0
    verify=0
    while [ $# -gt 0 ]; do
        case "$1" in
            --disk|-d) shift; disk=${1:-} ;;
            --dir) shift; dir=${1:-} ;;
            --keys|-k) shift; keydir=${1:-} ;;
            --dry-run|-n) dry=1 ;;
            --verify) verify=1 ;;
            *) die "unknown sign option: $1" ;;
        esac
        shift
    done
    key="$keydir/$KEY_NAME.key"
    crt="$keydir/$KEY_NAME.crt"
    [ -f "$key" ] && [ -f "$crt" ] || die "signing key not found in $keydir (run: FentoySecureBoot.sh keygen)"
    if [ "$verify" = "1" ]; then
        need_cmd sbverify
    else
        need_cmd sbsign
    fi
    if [ -n "$disk" ] && [ -n "$dir" ]; then
        die "use either --disk or --dir, not both"
    fi
    [ -n "$disk" ] || [ -n "$dir" ] || die "sign needs --disk /dev/sdX or --dir /path/to/mounted/partition"

    mnt=""
    root="$dir"
    if [ -n "$disk" ]; then
        part=$(resolve_part "$disk") || exit 1
        if [ "$dry" = "1" ] && [ ! -d /sys/class/block/$(basename "$part") ]; then
            die "partition $part not found"
        fi
        if [ "$dry" = "1" ]; then
            # In dry-run mode still inspect the filesystem read-only when possible.
            say "dry-run: would mount $part and process Fentoy EFI files"
            for rel in $SIGN_FILES; do
                if [ "$verify" = "1" ]; then say "  would verify $rel"; else say "  would sign $rel"; fi
            done
            return 0
        fi
        [ "$(id -u)" = "0" ] || die "mounting $part needs root (use sudo, or --dir on a mounted partition)"
        mnt=$(mktemp -d) || die "mktemp failed"
        if ! mount -t vfat -o rw "$part" "$mnt"; then
            rmdir "$mnt" 2>/dev/null
            die "failed to mount $part (is it the Fentoy EFI partition?)"
        fi
        root="$mnt"
    fi

    failures=0
    say "Fentoy Secure Boot $([ "$verify" = "1" ] && echo verify || echo sign) in $root"
    for rel in $SIGN_FILES; do
        if [ "$verify" = "1" ]; then
            verify_one "$root" "$rel" "$crt" || failures=$((failures + 1))
        else
            sign_one "$root" "$rel" "$key" "$crt" "$dry" || failures=$((failures + 1))
        fi
    done

    if [ -n "$mnt" ]; then
        sync
        umount "$mnt" || { say "warning: failed to unmount $mnt"; failures=$((failures + 1)); }
        rmdir "$mnt" 2>/dev/null
    fi

    if [ "$failures" -gt 0 ]; then
        say ""
        say "$failures file(s) failed or are not signed."
        return 1
    fi
    if [ "$verify" != "1" ]; then
        say ""
        say "Done. Enroll the key (once per machine), then boot with Secure Boot enabled:"
        say "  sudo sh FentoySecureBoot.sh enroll"
    fi
    return 0
}

cmd_enroll() {
    cer=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --cert|-c) shift; cer=${1:-} ;;
            *) die "unknown enroll option: $1" ;;
        esac
        shift
    done
    [ -n "$cer" ] || cer="$(sb_dir)/$KEY_NAME.cer"
    [ -f "$cer" ] || die "certificate not found: $cer (run keygen first)"
    need_cmd mokutil "install mokutil (package: mokutil)"
    say "mokutil will ask for a one-time password (8-16 characters)."
    say "You will enter it in the MokManager screen after reboot."
    if ! mokutil --import "$cer"; then
        die "mokutil --import failed (is Secure Boot enabled and shim installed?)"
    fi
    say ""
    say "Key queued for enrollment. Reboot, and in the MokManager screen choose:"
    say "  Enroll MOK -> Continue -> Yes -> enter the password -> Reboot"
    say "After that Fentoy boots with Secure Boot enabled using your MOK key."
}

cmd_status() {
    say "Secure Boot helper status"
    if command -v mokutil >/dev/null 2>&1; then
        mokutil --sb-state 2>&1 | sed 's/^/  /'
        if mokutil --list-enrolled 2>/dev/null | grep -qi "Fentoy"; then
            say "  MOK: Fentoy key is enrolled"
        else
            say "  MOK: no Fentoy key found in the enrolled list (or not readable as non-root)"
        fi
    else
        say "  mokutil not installed"
    fi
    d=$(sb_dir)
    if [ -f "$d/$KEY_NAME.key" ] && [ -f "$d/$KEY_NAME.crt" ]; then
        say "  keys: $d"
    else
        say "  keys: none in $d (run: FentoySecureBoot.sh keygen)"
    fi
    for c in sbsign sbverify openssl; do
        if command -v "$c" >/dev/null 2>&1; then
            say "  $c: $(command -v "$c")"
        else
            say "  $c: missing"
        fi
    done
}

cmd_help() {
    cat <<'EOF'
Fentoy Secure Boot helper

  FentoySecureBoot.sh keygen [--out DIR] [--force]
      Create a personal Secure Boot signing key (RSA-2048) and certificate.
      Default directory: ~/.config/fentoy/secureboot

  FentoySecureBoot.sh sign --disk /dev/sdX [--keys DIR] [--dry-run]
  FentoySecureBoot.sh sign --dir /path/to/mounted/efi-partition [--keys DIR]
      Sign the Fentoy EFI loaders in partition 2 of a Fentoy USB disk
      (GRUB, fentoy_*.efi, fentoyutil_*.efi, iso9660/udf drivers, wimboot).
      The Microsoft-signed shim and MokManager are left untouched.

  FentoySecureBoot.sh verify --disk /dev/sdX | --dir PATH [--keys DIR]
      Check that every Fentoy EFI loader carries a signature from your key.

  FentoySecureBoot.sh enroll [--cert FILE]
      Queue the Fentoy certificate for MOK enrollment with mokutil. Requires
      a reboot and confirming "Enroll MOK" in the blue MokManager screen.

  FentoySecureBoot.sh status
      Show Secure Boot state, MOK state, key directory and tool availability.

Requirements: openssl, sbsigntool (sbsign/sbverify), mokutil. On Debian/Ubuntu:
  sudo apt install openssl sbsigntool mokutil
On Fedora/RHEL:
  sudo dnf install openssl sbsigntools mokutil

After installing Fentoy (or upgrading it), re-run "sign" to sign the new files.
EOF
}

cmd=${1:-help}
[ $# -gt 0 ] && shift
case "$cmd" in
    keygen|gen-key|key) cmd_keygen "$@" ;;
    sign) cmd_sign "$@" ;;
    verify) cmd_sign --verify "$@" ;;
    enroll|import) cmd_enroll "$@" ;;
    status|state) cmd_status "$@" ;;
    help|-h|--help) cmd_help ;;
    *) say "unknown command: $cmd"; cmd_help; exit 2 ;;
esac
