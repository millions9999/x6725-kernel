#!/bin/sh
# X6725 Standalone Kali Hardware Bring-Up Script (Phase 4/5)
# Loads vendor .ko modules copied to /lib/modules/$(uname -r)/vendor_dlkm
# (exact order verified from vendor_boot_a modules.load.recovery & /odm/etc/init/wcn.rc).

set -u
MOD_DIR="/opt/x6725/modules"
FW_DIR="/lib/firmware"

load_mod() {
    m="$1"
    if [ -f "${MOD_DIR}/${m}" ]; then
        insmod "${MOD_DIR}/${m}" 2>/dev/null || echo "[x6725-hw] skip/already loaded: ${m}"
    fi
}

echo "[x6725-hw] 1) Core power, PMIC, clocks, fuel gauge, poweroff..."
for m in \
    sc27xx_adc.ko sc27xx-poweroff.ko sc27xx-vibra.ko \
    pinctrl.ko pinctrl-sprd.ko pinctrl-sprd-qogirl6.ko \
    spi-sprd.ko pwm-sprd.ko \
    tran_charge_class.ko sprd_battery_info.ko sc27xx_fuel_gauge.ko \
    sc76930_charger.ko tran_charger.ko sprd-charger-manager.ko \
    sc27xx_pd.ko leds-sc27xx-bltc.ko ledtrig-pattern.ko; do
    load_mod "$m"
done

echo "[x6725-hw] 2) DRM display & touch (card0 / card0-DSI-1 / mtk-tpd)..."
for m in \
    apsys-dvfs.ko tran-bias.ko sprd-dmabuf.ko sprd-drm.ko sprd-gsp.ko \
    adaptive-ts.ko novatek_nt36528_spi_ts.ko nvt_nt36xxx_spi_ts.ko; do
    load_mod "$m"
done

echo "[x6725-hw] 3) Built-in WCN: Wi-Fi (wlan0), Bluetooth, GNSS, FM..."
for m in \
    unisoc_wcn_bsp.ko \
    cfg80211.ko \
    sprd_wlan_combo.ko \
    sprdbt_tty.ko \
    unisoc_gnss_common_ctl_all.ko \
    unisoc_gnss_dbg.ko \
    unisoc_gnss_pmnotify_ctl.ko \
    sprd_fm.ko; do
    load_mod "$m"
done

# Ensure rfkill permissions for NetworkManager / BlueZ
chmod 660 /sys/class/rfkill/rfkill*/state /sys/class/rfkill/rfkill*/type 2>/dev/null || true

# Note: connmgr (/vendor/bin/connmgr) powers/downloads wcnmodem.bin into the WCN chip.
# Once Phase 3 verifies its ELF NEEDED libraries, launch it inside its minimal Bionic
# runtime prefix at /opt/x6725/wcn-runtime (no Android OS running).
if [ -x /opt/x6725/wcn-runtime/run-connmgr.sh ]; then
    echo "[x6725-hw] Starting Unisoc connmgr firmware loader..."
    /opt/x6725/wcn-runtime/run-connmgr.sh &
fi

echo "[x6725-hw] Done. Check: ls /dev/dri/ /sys/class/rfkill/ && ip link"
