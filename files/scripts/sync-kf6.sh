#!/usr/bin/env bash
# KDE Frameworks (kf6-*) must be one version. Fedora's kio packages only require the soname
# libKF6CoreAddons.so.6, not a version, so installing our RPMs can pull kf6-kio 6.33 into an image whose
# base has kf6-kcoreaddons 6.32 (12 Dec: libKF6KIOWidgets → "undefined symbol KFormat::formatByteSize",
# AppGrid and every program using KIO failed to load, check-appgrid.sh stopped all three builds).
# Upgrading every installed kf6-* together makes them match; with nothing newer it does nothing.
set -oue pipefail

dnf5 -y upgrade 'kf6-*' || true

# Show the result in the build log, and stop if the versions still differ between the core libraries
core=$(rpm -q --qf '%{VERSION}\n' kf6-kcoreaddons)
for pkg in kf6-kio-core kf6-kio-widgets kf6-kconfig kf6-ki18n; do
    v=$(rpm -q --qf '%{VERSION}\n' "$pkg" 2>/dev/null || true)
    echo "$pkg $v (kf6-kcoreaddons $core)"
    if [[ -n "$v" && "$v" != "$core" ]]; then
        echo "KDE Frameworks are not one version: $pkg $v, kf6-kcoreaddons $core" >&2
        exit 1
    fi
done
