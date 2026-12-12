#!/usr/bin/env bash
# Can the packages GOBLINCAKES Config layers with rpm-ostree still be installed on this image?
# 12 Dec: an image with KDE Gear in two releases reached users, and everyone with Config → Kalender on
# (kdepim-addons, kdepim-runtime, merkuro layered) got "Could not depsolve transaction" on every update.
# A dry run here (resolve only, nothing installed) stops the build instead, so such an image never ships.
# The lists are read from goblincakes-tweak itself (packages=(…)), so there is only one place to change them.
# Keep this near the end of the recipe: the repos must be the ones the finished image has enabled.
set -oue pipefail

tweak=/usr/libexec/goblincakes-tweak
mapfile -t pkgs < <(sed -n 's/^[[:space:]]*packages=(\([^)]*\)).*/\1/p' "$tweak" | tr ' ' '\n' | sed '/^$/d' | sort -u)
if [[ ${#pkgs[@]} -eq 0 ]]; then
    echo "check-layerable: no packages=(…) found in $tweak – the check would test nothing" >&2
    exit 1
fi
echo "Config can layer: ${pkgs[*]}"

# --assumeno: resolve and show the transaction, then stop. Resolving fails → "Failed to resolve the transaction".
out=$(dnf5 install --assumeno "${pkgs[@]}" 2>&1) || true
# In the log: what would change in the image (if anything), the problems and the summary – not the long install list
echo "$out" | sed -n '/^\(Upgrading\|Downgrading\|Removing\|Reinstalling\):$/,/^[A-Z]/p; /Problem/,$p; /^Transaction Summary/,$p' | head -60
if grep -q -E "Failed to resolve the transaction|^ *Problem( [0-9]+)?:" <<<"$out"; then
    echo "Config's layered packages (${pkgs[*]}) can't be installed on this image – users with them would" >&2
    echo "get 'Could not depsolve transaction' on every update. The problems are listed above." >&2
    exit 1
fi
# rpm-ostree can only add packages: the image's own are locked. dnf5 happily solves a conflict by upgrading
# them (12 Dec: "Upgrading: 2 packages" – kio-gdrive and libkgapi), which rpm-ostree can't, so that's a failure too.
changes=$(grep -E "^ *(Upgrading|Downgrading|Replacing|Removing|Reinstalling)[a-z ]*: *[1-9]" <<<"$out" || true)
if [[ -n "$changes" ]]; then
    echo "Config's layered packages (${pkgs[*]}) would need to change the image's own packages:" >&2
    echo "$changes" >&2
    echo "rpm-ostree can't do that – users with them would get 'Could not depsolve transaction' on every update." >&2
    echo "Which packages: the Upgrading/Replacing lines in the list above." >&2
    exit 1
fi
if ! grep -q -E "Transaction Summary|Operation aborted|already installed|Nothing to do" <<<"$out"; then
    echo "check-layerable: dnf5 gave an answer this check doesn't know (see above)" >&2
    exit 1
fi
echo "Config's layered packages resolve on this image"
