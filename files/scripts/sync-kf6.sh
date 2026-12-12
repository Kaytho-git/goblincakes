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

# KDE Gear (the apps and PIM libraries, versions like 26.08.2) must be one release too. The kf6 upgrade
# above pulled akonadi-server 26.12 and Qt 6.12 while kio-gdrive and libkgapi stayed on 26.08 (12 Dec):
# the image itself worked, but layered kdepim-runtime/merkuro (26.12 from Fedora) could no longer be
# resolved and every rpm-ostree upgrade stopped with "Could not depsolve transaction".
# Gear packages: version YY.(04|08|12).N and a KDE web address (poppler etc. use the same numbering).
gear() {
    rpm -qa --qf '%{NAME} %{VERSION} %{URL}\n' \
        | awk '$2 ~ /^[0-9][0-9]\.(04|08|12)\.[0-9]+$/ && $3 ~ /kde\.org|github\.com\/KDE\// {
                   split($2, v, "."); print $1, v[1] "." v[2] }'
}
newest=$(gear | awk '{ print $2 }' | sort -V | tail -1)
behind=$(gear | awk -v n="$newest" '$2 != n { print $1 }')
if [[ -n "$behind" ]]; then
    echo "KDE Gear behind $newest:" $behind
    # shellcheck disable=SC2086 # one package name per word
    dnf5 -y upgrade $behind || true
fi
newest=$(gear | awk '{ print $2 }' | sort -V | tail -1)
behind=$(gear | awk -v n="$newest" '$2 != n { print $1 " " $2 }')
echo "KDE Gear $newest"
if [[ -n "$behind" ]]; then
    echo "KDE Gear is not one release (newest $newest) – layered KDE packages would stop every update:" >&2
    echo "$behind" >&2
    exit 1
fi
