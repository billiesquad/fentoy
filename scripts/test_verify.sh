#!/bin/sh
# Run from any directory. Only temporary files are used.
set -eu
cli=$(cd "$(dirname "$0")/../INSTALL" && pwd)/fentoyctl
tmp=$(mktemp -d)
trap 'rm -f "$tmp/test image.iso" "$tmp/test image.iso.sha256"; rmdir "$tmp"' EXIT
cd "$tmp"
export XDG_CONFIG_HOME="$tmp"
file='test image.iso'
printf abc > "$file"
hash=ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
expect() {
    want=$1
    shift
    rc=0
    sh "$cli" "$@" || rc=$?
    [ "$rc" = "$want" ] || { echo "Expected $want, received $rc" >&2; exit 1; }
}
expect 2 verify "$file"
expect 0 verify "$file" "$hash"
printf '%s  %s\r\n' "$hash" "$file" > "$file.sha256"
expect 0 verify "$file"
printf 'SHA256 (%s) = %s\n' "$file" "$hash" > "$file.sha256"
expect 0 --json verify "$file"
printf bad >> "$file"
expect 1 --json verify "$file"
printf '%sz\n' "$hash" > "$file.sha256"
expect 2 verify "$file"
expect 2 verify missing.iso "$hash"
echo 'Image verification tests passed.'
