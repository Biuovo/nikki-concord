#!/bin/sh
# Experimental drop-in /usr/bin/mihomo wrapper for the original OpenWrt Nikki.
# Nikki launches its core as `mihomo -d <dir>` and tests it with `-t`.
# Concord's standalone CLI spells those operations `concord run -d <dir>` and
# `concord -t -c <dir>/config.yaml --home <dir>`.
set -eu

CORE=/usr/bin/concord
dir=
check=0

while [ "$#" -gt 0 ]; do
    case "$1" in
        -d|--directory)
            [ "$#" -ge 2 ] || { echo 'mihomo wrapper: -d needs a directory' >&2; exit 2; }
            dir=$2
            shift 2
            ;;
        -t)
            check=1
            shift
            ;;
        -v|-V|--version)
            # Original Nikki reads the third field after filtering for "Mihomo".
            echo 'Mihomo Concord 0.1.0'
            exit 0
            ;;
        *)
            echo "mihomo wrapper: unsupported argument: $1" >&2
            exit 2
            ;;
    esac
done

[ -n "$dir" ] || { echo 'mihomo wrapper: no -d directory supplied' >&2; exit 2; }

if [ "$check" = 1 ]; then
    exec "$CORE" -t -c "$dir/config.yaml" --home "$dir"
fi
exec "$CORE" run -d "$dir"
