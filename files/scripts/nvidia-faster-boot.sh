#!/usr/bin/env bash
# A faster start for goblincakes-nvidia (1 Jan 2027). Measured on the user's computer: 3.6 s of the start went
# to loading i915 and amdgpu before the Nvidia driver, on a computer with neither, and a third of the
# initramfs GRUB has to read was nouveau's firmware.
#   - Nvidia's package (99-nvidia.conf) forces i915 and amdgpu in before nvidia. They stay in the initramfs, but
#     udev loads them – only when such a card is there (laptops with two cards).
#   - nouveau/nova are blacklisted in this variant anyway: left out, 331 → 225 MB.
# Only this variant: goblincakes starts Nvidia cards with nouveau, and goblincakes-nvidia-legacy (laptop with
# Intel + Nvidia) gets it when it has been tried here. Runs before the initramfs module in common-modules.yml.
set -euo pipefail

dir=/usr/lib/dracut/dracut.conf.d
# The name sorts after 99-nvidia.conf and 99-zz-goblincakes-no-peermem.conf, whose list it changes
cat > "$dir/99-zzz-goblincakes-nvidia-boot.conf" <<'EOF'
# GOBLINCAKES: files/scripts/nvidia-faster-boot.sh
force_drivers="${force_drivers//i915/}"
force_drivers="${force_drivers//amdgpu/}"
add_drivers+=" i915 amdgpu "
omit_drivers+=" nouveau nova_core nova_drm "
EOF
grep -H force_drivers "$dir"/*.conf
