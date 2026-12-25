#!/bin/sh
# X6725 Pre-Android Dual-Boot Selector (DRAFT - Phase 2)
# Goal:
#   - Normal boot (no flag, no Volume Up): exec Magisk 31.1 /init -> Android 15 untouched.
#   - Kali boot (one-time flag OR Volume Up held + LABEL=KALI_ROOT present):
#       Skip Android completely, mount /vendor_dlkm (ro), load critical .ko modules
#       (PMIC/poweroff, USB-C/MUSB, storage, DRM display, touch), mount KALI_ROOT,
#       and exec switch_root into standalone Kali /sbin/init (systemd).
#
# NOTE: Do NOT pack into boot_a.img until Phase 1 CRC diff passes and static
#       busybox + dynamic-partition dm-linear mount helper are verified.

set -u
export PATH=/sbin:/bin:/usr/sbin:/usr/bin

KALI_LABEL="KALI_ROOT"
BOOT_FLAG="/tranfs/boot_kali_once"
ANDROID_INIT="/init.magisk"

boot_android() {
    echo "[x6725-boot] Handing off to Android 15 + Magisk..."
    exec "$ANDROID_INIT" "$@"
}

# Mount essential virtual filesystems (will be unmounted or moved on switch_root)
mount -t proc proc /proc 2>/dev/null || true
mount -t sysfs sysfs /sys 2>/dev/null || true
mount -t devtmpfs devtmpfs /dev 2>/dev/null || mount -t tmpfs tmpfs /dev 2>/dev/null || true

# Check if user requested Kali (flag file or Volume Up key check)
WANT_KALI=0
if [ -f "$BOOT_FLAG" ]; then
    WANT_KALI=1
    rm -f "$BOOT_FLAG" 2>/dev/null || true
fi

# Hook for Volume Up check (gpio-keys /dev/input/event*) once static helper is added
if [ "$WANT_KALI" -eq 0 ] && [ -x /sbin/check_volup ]; then
    if /sbin/check_volup 2000; then
        WANT_KALI=1
    fi
fi

if [ "$WANT_KALI" -eq 0 ]; then
    boot_android "$@"
fi

echo "[x6725-boot] Kali boot requested. Looking for LABEL=${KALI_LABEL}..."

# Load early USB-C/MUSB host & storage modules from staged /lib/modules if present
if [ -f /lib/modules/early_usb.list ]; then
    while IFS= read -r mod; do
        [ -z "$mod" ] && continue
        case "$mod" in \#*) continue ;; esac
        insmod "/lib/modules/$mod" 2>/dev/null || true
    done < /lib/modules/early_usb.list
fi

# Wait up to 8 seconds for USB flash drive partition with LABEL=KALI_ROOT
ROOT_DEV=""
i=0
while [ "$i" -lt 16 ]; do
    ROOT_DEV=$(blkid -L "$KALI_LABEL" 2>/dev/null || true)
    [ -n "$ROOT_DEV" ] && break
    sleep 0.5
    i=$((i + 1))
done

if [ -z "$ROOT_DEV" ]; then
    echo "[x6725-boot] ${KALI_LABEL} not found -> falling back to Android 15."
    boot_android "$@"
fi

mkdir -p /newroot
if ! mount -t ext4 -o rw,noatime "$ROOT_DEV" /newroot; then
    echo "[x6725-boot] Failed to mount ${ROOT_DEV} -> falling back to Android 15."
    boot_android "$@"
fi

if [ ! -x /newroot/sbin/init ]; then
    echo "[x6725-boot] /sbin/init missing on ${ROOT_DEV} -> falling back to Android 15."
    umount /newroot || true
    boot_android "$@"
fi

echo "[x6725-boot] Switching root to standalone Kali Linux on ${ROOT_DEV}..."
mount --move /proc /newroot/proc
mount --move /sys /newroot/sys
mount --move /dev /newroot/dev
exec switch_root /newroot /sbin/init
