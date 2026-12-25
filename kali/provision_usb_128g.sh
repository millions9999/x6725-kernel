#!/usr/bin/env bash
# Safe helper to prepare a dedicated 128GB USB flash drive for standalone Kali Linux ARM64.
# Usage: sudo ./provision_usb_128g.sh /dev/sdX   (MUST be the USB flash drive, NOT phone/PC disk!)
set -euo pipefail

DEV="${1:-}"
if [ -z "$DEV" ] || [ ! -b "$DEV" ]; then
    echo "Usage: sudo $0 /dev/sdX"
    lsblk -d -o NAME,SIZE,TRAN,MODEL
    exit 1
fi

echo "========================================================"
echo "WARNING: ALL DATA ON ${DEV} WILL BE ERASED!"
lsblk -o NAME,SIZE,FSTYPE,LABEL,TRAN,MODEL "$DEV"
echo "========================================================"
read -r -p "Type EXACTLY 'ERASE_${DEV##*/}' to continue: " CONFIRM
if [ "$CONFIRM" != "ERASE_${DEV##*/}" ]; then
    echo "Aborted."
    exit 1
fi

# Unmount any mounted partitions on $DEV
for p in "${DEV}"*; do
    [ "$p" = "$DEV" ] && continue
    umount "$p" 2>/dev/null || true
done

# Single GPT ext4 partition labeled KALI_ROOT (boot_selector looks for LABEL=KALI_ROOT)
parted -s "$DEV" mklabel gpt
parted -s "$DEV" mkpart KALI_ROOT ext4 1MiB 100%
sleep 1
PART="${DEV}1"
if [ ! -b "$PART" ]; then
    PART="${DEV}p1"
fi

mkfs.ext4 -F -L KALI_ROOT "$PART"

MNT=/mnt/kali_usb_setup
mkdir -p "$MNT"
mount "$PART" "$MNT"

# Reserve 4G swapfile to help phone's 4GB RAM during XFCE / Kali tools
fallocate -l 4G "$MNT/swapfile" || dd if=/dev/zero of="$MNT/swapfile" bs=1M count=4096 status=progress
chmod 600 "$MNT/swapfile"
mkswap "$MNT/swapfile"

# Prepare X6725 directories
mkdir -p "$MNT/opt/x6725/modules" "$MNT/opt/x6725/wcn-runtime" "$MNT/lib/firmware" "$MNT/etc/systemd/system"

echo "Formatted ${PART} as ext4 LABEL=KALI_ROOT with 4G swapfile at ${MNT}."
echo "Next steps: extract Kali ARM64 rootfs into ${MNT}, copy x6725-hw-init.{sh,service}, vendor_dlkm .ko modules, and WCN firmware."
