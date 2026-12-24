# X6725 Custom GKI Kernel (Standalone Linux / Full Control)

هاتف **Infinix X6725** (`ums9230_X6725_go` — `UMS9230E / T7250`) — Android 15 — نواة `5.15.194-android13-8-00017-g21eff5745371-ab15169140`.

## الهدف
- الحفاظ الكامل على توافق الـ **176 ملف `.ko`** الخاصة بالمصنع (شاشة، لمس، GPU، بطارية، USB، صوت، كاميرا، **واي فاي وبلوتوث عادي بدون أي تعديل**).
- تفعيل دعم تشغيل **Linux / Kali مستقل** (PID 1 `systemd` + `udev` + واجهة رسومية من فلاشة USB OTG 128GB) مع تحكم كامل بالنظام والهاردوير.

## الملفات
- `.github/workflows/build_x6725_kernel.yml`: يبني النواة الأصلية (`baseline`) والنسختين (`kmi_safe` و`full`) من المصدر الرسمي `android13-5.15-2025-12` (`clang-r450784e`) ويقارن الـ **MODVERSIONS CRC** تلقائياً ضد رموز **Unisoc + Transsion**.
- `configs/x6725_kali_kmi_safe.fragment`: إضافات آمنة لا تغيّر `task_struct`/`cred` (تترك `CONFIG_CFG80211` مغلقاً للواي فاي الأصلي).
- `configs/x6725_kali_full.fragment`: كل إضافات التحكم الكامل (`SYSVIPC`, `PID_NS`, `USER_NS`, `CGROUP_PIDS`, `CGROUP_DEVICE`, `DEVTMPFS`, إلخ) لمقارنة أثرها على الـ CRC.
- `scripts/crc_diff.py`: مقارنة `Module.symvers` بين النسخة الأصلية والمعدلة.
- `scripts/repack_boot_v4.py`: إعادة حزم `boot_a.img` (header v4) مع الاحتفاظ بـ Magisk ramdisk كما هو.
