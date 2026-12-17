#!/bin/sh
# Experimental drop-in /usr/bin/mihomo wrapper for the original OpenWrt Nikki.
# Nikki launches its core as `mihomo -d <dir>` and tests it with `-t`.
# Concord's CLI spells those operations `concord run -d <dir>` and
# `concord -t -c <dir>/config.yaml --home <dir>`.
#
# The r55 core also contains the patched OpenWrt controller. When started with
# NIKKIC_CONTROLLER_CONFIG it serves a local dashboard and API on the original
# Nikki ports. We synthesize that controller JSON from Nikki's run config so
# the original "Open Dashboard" button keeps working. The API secret is copied
# unchanged; no router-wide SSL or proxy setting is modified.
set -eu
umask 077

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

# The bundled Zashboard comes from the installed Nikkic package. Prefer its
# canonical static directory; the other candidates keep this wrapper useful
# if the dashboard was installed under an alternative path.
dashboard_root=
for candidate in \
    /usr/share/nikkic/dashboard \
    /usr/share/nikki/dashboard \
    /www/zashboard
do
    if [ -f "$candidate/index.html" ]; then
        dashboard_root=$candidate
        break
    fi
done

if [ -z "$dashboard_root" ]; then
    echo 'mihomo wrapper: dashboard assets not found; starting API-only mode' >&2
    exec "$CORE" run -d "$dir"
fi

runtime=${NIKKIC_CONCORD_WRAPPER_RUNTIME:-/var/run/concord-wrapper}
mkdir -p "$runtime"
controller="$runtime/controller.json"

# Same controller projection used by Nikkic's core.sh. yq is a dependency of
# original Nikki; values such as the API secret never appear in argv or logs.
NIKKIC_RUN="$dir" NIKKIC_DASHBOARD_ROOT="$dashboard_root" \
    yq -M -o=json '{
        "Listen": (."external-controller" // ""),
        "TLSListen": (."external-controller-tls" // ""),
        "Certificate": (.tls.certificate // ""),
        "Key": (.tls."private-key" // ""),
        "Secret": (.secret // ""),
        "DashboardURL": (."external-ui-url" // ""),
        "DashboardName": (."external-ui-name" // ""),
        "DashboardRoot": strenv(NIKKIC_DASHBOARD_ROOT),
        "Home": strenv(NIKKIC_RUN),
        "StoreSelected": (.profile."store-selected" // false)
    }' "$dir/config.yaml" > "$controller"
chmod 600 "$controller"
export NIKKIC_CONTROLLER_CONFIG="$controller"

# The patched controller serves /ui and /ui/<name> without Bearer auth, then
# authenticates API calls with the same profile secret as before.
exec "$CORE" run -d "$dir"
