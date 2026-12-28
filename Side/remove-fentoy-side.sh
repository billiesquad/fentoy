#!/bin/sh
set -eu
app="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/FentoySide"
if [ "$#" = 0 ]; then
    exec "$app" --remove
fi
exec "$app" remove "$@"
