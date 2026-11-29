#!/usr/bin/env bash
# Only real kernels in /usr/lib/modules: a folder without the kernel itself (vmlinuz) goes
# before the initramfs step. Universal Blue's kinoite-main:45 brought a 7.3.6 folder with only
# a leftover initramfs next to its kernel 7.3.4 (29 Nov) – BlueBuild then built a boot image
# for it too, the ISO picked it, and the update box showed "Ny Linux-kärna 7.3.6".
# Stops the build unless exactly one real kernel is left.
set -oue pipefail

for dir in /usr/lib/modules/*/; do
    [ -f "${dir}vmlinuz" ] && continue
    echo "Removing ${dir%/} (no kernel in it: $(ls -A "$dir" | head -5 | tr '\n' ' '))"
    rm -rf "${dir%/}"
done
kernels=$(find /usr/lib/modules -mindepth 2 -maxdepth 2 -name vmlinuz | wc -l)
if [ "$kernels" != 1 ]; then
    echo "ERROR: $kernels kernels in /usr/lib/modules, expected exactly one:" >&2
    ls /usr/lib/modules >&2
    exit 1
fi
echo "Kernel: $(basename "$(dirname "$(find /usr/lib/modules -mindepth 2 -maxdepth 2 -name vmlinuz)")")"
