<p align="center">
  <img src="assets/banner.svg" alt="SnowKernel — Oplus ColorOS 17 Edition (GKI 6.1.157)" width="100%" />
</p>

<p align="center">
  <img src="https://img.shields.io/badge/OS-ColorOS%2017%20(Android%2017)-0EA5E9?style=for-the-badge&logo=android&logoColor=white" alt="ColorOS 17" />
  <img src="https://img.shields.io/badge/Platform-Oplus%20SM8650%20(GKI%206.1.157)-2563EB?style=for-the-badge&logo=linux&logoColor=white" alt="Oplus SM8650 GKI 6.1.157" />
  <img src="https://img.shields.io/badge/Root-SukiSU--Nova%20v3.0.0-7C3AED?style=for-the-badge" alt="SukiSU-Nova v3.0.0" />
  <img src="https://img.shields.io/badge/Stealth-NoMount%20%2B%20SuSFS%20v2.4.0-0891B2?style=for-the-badge" alt="NoMount and SuSFS v2.4.0" />
  <img src="https://img.shields.io/badge/Toolchain-Clang%2020.1.8%20%2B%20LLD-EA580C?style=for-the-badge&logo=llvm&logoColor=white" alt="Clang 20.1.8" />
  <img src="https://img.shields.io/badge/Verification-6%2F6%20Gates%20%C2%B7%200%20CRC%20Breaks-059669?style=for-the-badge" alt="6/6 Verification Gates" />
</p>

<p align="center">
  <b>Production-hardened, KMI-safe GKI <code>6.1.157</code> custom kernel suite for Oplus (OPPO / OnePlus / Realme) devices running ColorOS 17.</b>
</p>

<p align="center">
  <a href="#-device-compatibility">Compatibility</a> &bull;
  <a href="#-key-features">Features</a> &bull;
  <a href="#-architecture">Architecture</a> &bull;
  <a href="#-6-gate-verification">Verification</a> &bull;
  <a href="#-building-from-source">Build Guide</a> &bull;
  <a href="#-flashing-guide">Flashing</a> &bull;
  <a href="#-troubleshooting">Troubleshooting</a> &bull;
  <a href="#-credits">Credits</a>
</p>

---

**SnowKernel (Oplus ColorOS 17 Edition)** is a KMI-compliant **Android 14 GKI `6.1.157`** kernel build suite tailored for **ColorOS 17 (Android 17 / SDK 37)** on **Oplus Snapdragon 8 Gen 3 (`SM8650 / Pineapple`)** devices, based on [`OnePlusOSS/android_kernel_common_oneplus_sm8650`](https://github.com/OnePlusOSS/android_kernel_common_oneplus_sm8650) (`oneplus/sm8650_b_16.0.0_oneplus_13r` @ `7a7ae28e849b`).

It ships with the **3 critical ColorOS 17 `6.1.157` bootloop & memory-leak fixes**, **4 Android 17 Kconfig flags**, **SukiSU-Nova v3.0.0**, dual-layer stealth (**NoMount Prism + SuSFS v2.4.0 Hardened**), **clean `/proc/config.gz` spoofing**, **Linux 6.1 CVE backports**, **Baseband Guard**, **BBRv3**, **ADIOS I/O**, **LZ4 v1.10.0 ARMv8 ASM**, and **ZSTD 1.5.7** — all validated through **6 automated post-build gates** (**`8,435 / 8,765` KMI symbols checked · `0 CRC changed`**).

---

## 📱 Device Compatibility

> [!IMPORTANT]
> **Universal Oplus GKI `6.1.157` vs. Device-Specific `boot.img`:**
> - **AnyKernel3 `.zip`** preserves your device's own ramdisk, boot header, and DTB — making it suitable for **Oplus (OPPO / OnePlus / Realme) `SM8650` devices** running **ColorOS 17 / OxygenOS 17 / Realme UI** on the **`android14-6.1` (`6.1.157-android14-11-o-*`)** kernel branch.
> - **Fastboot `boot.img`** is strictly **device & firmware specific** (default reference target: **Realme GT6 RMX3800 — ColorOS `17.0.1.200`**). Never flash another model's `boot.img` onto your device.

| Tier | Target Devices | Kernel / OS Requirement | Flash Method | Status |
| :--- | :--- | :--- | :--- | :---: |
| **Reference Device** | **Realme GT6 (CN — RMX3800 / RE5C4FL1)** | ColorOS `17.0.1.200(CN01)` · `6.1.157-android14-11-o-gfa18a61ca1b1` | AnyKernel3 `.zip` or Fastboot `boot.img` | ✅ **Verified** |
| **Oplus SM8650 Family** | **OnePlus 12**, **OnePlus 13R / Ace 5**, **OnePlus Ace 3 Pro**, **OPPO Find X7 Ultra**, & other **Oplus SM8650** models | ColorOS 17 / OxygenOS 17 / Realme UI on **GKI `6.1.157-android14-11-o-*`** | **AnyKernel3 `.zip` only** *(or build with your device's `CUSTOM_SUFFIX`)* | 🟡 **GKI Compatible** |
| **Unsupported Kernels** | Oplus **SM8750** (`android15-6.6`, e.g. OnePlus 13), **SM8550** (`5.15`), or **MediaTek Dimensity** | Different GKI / KMI generation | Do **NOT** flash | ❌ **Incompatible** |

> [!CAUTION]
> Before flashing on any Oplus device other than the reference Realme GT6 `17.0.1.200`, verify your stock kernel string via ADB or Termux:
> ```bash
> uname -r
> # Expected pattern: 6.1.157-android14-11-o-<hash>
> ```
> Always back up your stock `boot.img` and `init_boot.img` before flashing. If your device uses a different vermagic suffix, build a matched AnyKernel3 package in minutes using [`CUSTOM_SUFFIX`](#-building-for-any-oplus-sm8650-coloros-17-device).

---

## ✨ Key Features

### 🛡️ ColorOS 17 / Linux `6.1.157` Critical Fixes
1. **`task_struct` KABI Slot Reorder (`fix_oplus_task_struct_kabi.py`):** Reorders `ANDROID_KABI_USE` slots in `include/linux/sched.h` to `2 = dmabuf_info`, `3 = sched_prop`, `4 = scx`, preventing stock Oplus vendor modules from dereferencing a mismatched `scx` struct pointer and causing first-stage bootloops.
2. **Duplicate `test_task_ux` Export Removal:** Drops `EXPORT_SYMBOL_GPL(test_task_ux)` from `block/blk-mq.c` because `vendor_boot/oplus_bsp_sched_assist.ko` owns that export on ColorOS 17.
3. **`p->scx` Memory Leak Fix (`fix_oplus_scx_leak.py`):** Restores `kfree(p->scx)` in `sched_ext_free()` and `scx_cancel_fork()` inside `kernel/sched/ext.c`.
4. **Android 17 / ColorOS 17 Kconfig Enablement:** Enables `CONFIG_IPC_NS=y`, `CONFIG_POSIX_MQUEUE=y`, `CONFIG_POSIX_MQUEUE_SYSCTL=y`, and `CONFIG_UDMABUF=y` in both the live kernel and the spoofed stock `/proc/config.gz`.

### 🥷 Root Engine & Dual-Layer Kernel Stealth
| Layer | Component | Highlights |
| :--- | :--- | :--- |
| **Root Core** | **SukiSU-Nova `v3.0.0`** (`builtin-new`) | Built-in KernelSU engine with LSM security hooks, `CONFIG_KSU_FEATURE_ADBROOT=y`, Kernel Extension Center, and NyaZygisk support. |
| **VFS Stealth** | **NoMount Prism** (`CONFIG_NOMOUNT=y`) + `_hook` / `_ghost` / `_pathhide` | Hookless VFS redirection with clean `/proc/mounts`, memory/map hiding (`maps`, `smaps`, `pagemap`, `mincore`, `statm`), and `statfs`/`getpriority` cloaking. |
| **Kernel Stealth** | **SuSFS `v2.4.0` Hardened** (`susfs4oki`) | Surgically reconciled over NoMount (`susfs_patch_surgery.py` + `assert_guard_sites.py`), L1 64-byte constant-time `susfs_sus_types_fast`, `fake_status` on `/sys/fs/selinux/status`, `dirty_edges` + `avd->seqno = 1`, calibrated `1x` timing equalisation, extended hiding (`xposed_data`, `xposed_file`, `yukizygisk_file`). Debug logs, `PRIORITY_UID_FILTER`, and `KPM` disabled. |
| **Config Cloak** | **Clean `/proc/config.gz` Spoof** | Redirects `IKCONFIG` (`config_data`) to a pre-patch stock ColorOS 17 `stock_defconfig` with zero root/custom config markers. |

### 🔐 Security, Performance, I/O & Networking
- **Linux `6.1` CVE Backports:** Applied strictly at fuzz `0` across `binder`, `futex`, `af_unix`, `posix-cpu-timers`, `tcp`, `ipv4`, `exfat`, `pipe`, and `wacom HID`, plus `unicode_bypass_fix_6.1+` and `ktime_get_warn_once`.
- **Baseband Guard (`CONFIG_BBG=y`):** Registered natively in `CONFIG_LSM` (`selinux,baseband_guard`) to guard modem/IMEI partitions.
- **CPU & Oplus Schedulers:** 120Hz Asymmetric Schedutil (`20ms` hold-time) + all 10 stock `CONFIG_OPLUS_*=y` performance/IO/scheduler flags (`CONFIG_OPLUS_FEATURE_PERFORMANCE_SCHED`, `CONFIG_OPLUS_SCHED_TUNE`, `CONFIG_OPLUS_FEATURE_SCHED_DDL`, `CONFIG_OPLUS_SCHED_GROUP_OPT`, etc.).
- **Storage & Memory:** **ADIOS I/O** (`CONFIG_MQ_IOSCHED_DEFAULT_ADIOS=y`, hot-switchable at runtime to `none`/`mq-deadline`/`kyber`) + **LZ4 v1.10.0 ARMv8 ASM** (`lib/lz4armv8.S`, KMI-safe visibility preserving CRC `0x4f4d78c5`/`0xc7c1107a`) + **ZSTD 1.5.7**.
- **Networking:** **BBRv3** default TCP congestion control (with KMI-safe per-socket private context patch `0003`), `FQ` / `FQ_CODEL` / `CAKE` qdiscs, `IP_NF_TARGET_TTL` / `IP6_NF_TARGET_HL`, `IP6_NF_NAT`, and full `IPSet` support.

---

## 🧩 Architecture

```mermaid
flowchart LR
    Base["OnePlusOSS SM8650 6.1.157\n(Commit 7a7ae28e849b)"] --> Fixes["ColorOS 17 Fixes\n(KABI Slot + test_task_ux + scx Leak + A17 Kconfig)"]
    Fixes --> Sec["Security & Net/IO\n(6.1 CVEs + BBG + BBRv3 + ADIOS + LZ4 ASM/ZSTD)"]
    Sec --> Stealth["Root & Dual-Layer Stealth\n(SukiSU-Nova v3.0 + NoMount Prism + SuSFS v2.4.0)"]
    Stealth --> Spoof["Clean /proc/config.gz\n(Pre-patch ColorOS 17 stock_defconfig)"]
    Spoof --> Build["Clang 20.1.8 + LLD 20\n(6-Gate KMI & Live .ko Audit)"]
    Build --> AK3["AnyKernel3 .zip\n(Multi-Oplus GKI 6.1.157)"]
    Build --> BootImg["Fastboot boot.img\n(Device-Specific Repack)"]
```

---

## ✅ 6-Gate Verification

Every build runs through **6 mandatory automated post-build gates** before packaging:

| Gate | Verification Target | Verified Result (Reference ColorOS `17.0.1.200`) |
| :---: | :--- | :--- |
| **Gate 1** | Full KMI ABI CRC vs `android/abi_gki_aarch64.stg` | `8,435 / 8,765` symbols checked · **`0 CRC changed`** |
| **Gate 2** | Critical exports & `task_struct` KABI layout | `kasan_flag_enabled` exported · `test_task_ux` unexported · slot 2 = `dmabuf_info` |
| **Gate 3** | GKI Kernel `Image` size envelope (`32–40 MB`) | `37,124,608 bytes` (`35.40 MB`) |
| **Gate 4** | Stock Vermagic & Build Timestamp | `6.1.157-android14-11-o-gfa18a61ca1b1` · `Sun Oct 18 09:41:36 UTC 2026` |
| **Gate 5** | Embedded `/proc/config.gz` (`extract-ikconfig`) | Clean ColorOS 17 stock config · **0 root/custom markers** |
| **Gate 6** | Live OTA `17.0.1.200` `1,055`-module `.ko` Audit *(when manifest present)* | **`0 duplicate exports`** · **`0 CRC mismatch`** · **`1,049 / 1,055` modules** exact CRC match *(120/120 `system_dlkm` + all hardware drivers)*\* |

> \* *Transparency note on Gate 6:* The 3 remaining closed-source Oplus module pairs (`oplus_bsp_sched_ext.ko`, `oplus_bsp_mm_ermreclaimd.ko`, `oplus_bsp_game_opt_oki.ko`) depend on proprietary HMBird/MGLRU hooks not yet published in upstream `OnePlusOSS 7a7ae28e849b`. They fail to load cleanly without blocking boot or breaking hardware modules; once OnePlus publishes a ColorOS 17 / HMBird `6.1.157+` source drop, SnowKernel will rebase directly onto it.

---

## 🛠️ Building from Source

### Host Requirements
- **OS:** Ubuntu 24.04 / 26.04 LTS, Debian 12 / 13, or Arch / CachyOS / Manjaro (`x86_64`) — native Linux or WSL2.
- **Toolchain:** **Clang 20 + LLD 20** (`/usr/lib/llvm-20/bin` on Ubuntu/Debian or `/usr/lib/llvm20/bin` on Arch). **Do not use Clang 17.**
- **Storage:** Case-sensitive Linux filesystem (`ext4`, `btrfs`, `xfs`) with **>= 15 GB** free space (never build inside NTFS/FAT32).
- **RAM:** >= 8 GB (16 GB or swap/zRAM recommended).

### Step 1 — Clone & Bootstrap Workspace
```bash
git clone https://github.com/lehieira/SnowKernel-Oplus.git
cd SnowKernel-Oplus
bash scripts/setup_linux_env.sh
```
> Do not invoke with `sudo bash`; the setup script requests `sudo` only when installing host packages, LLVM 20, and USB udev rules.

### Step 2 — Build SnowKernel

#### Option A: Universal Oplus AnyKernel3 `.zip` *(No stock `boot.img` required)*
```bash
ANYKERNEL_ONLY=1 bash ~/kernel_workspace/build_snowkernel_cos17.sh
```

#### Option B: Full Build (Fastboot `boot.img` + AnyKernel3 `.zip`)
Place your device's stock ColorOS 17 `boot.img` at `~/kernel_workspace/stock/boot_stock_cos17.img`, then run:
```bash
bash ~/kernel_workspace/build_snowkernel_cos17.sh
```

#### Building for Any Oplus SM8650 ColorOS 17 Device
Override the target vermagic suffix, timestamp, and device label to match your exact stock firmware (`uname -r` and `uname -v`):
```bash
DEVICE_NAME="OnePlus_12-SM8650-COS17" \
CUSTOM_SUFFIX="android14-11-o-g<your_stock_hash>" \
STOCK_TIMESTAMP="Sun Oct 18 09:41:36 UTC 2026" \
ANYKERNEL_ONLY=1 \
bash ~/kernel_workspace/build_snowkernel_cos17.sh
```

### Build Configuration Variables

| Variable | Default | Description |
| :--- | :--- | :--- |
| `WORKSPACE` | `$HOME/kernel_workspace` | Build workspace on a case-sensitive Linux filesystem |
| `OUTPUT_DIR` | `$WORKSPACE/output_cos17` | Output directory for `.zip` and `.img` artifacts |
| `STOCK_BOOT` | `$WORKSPACE/stock/boot_stock_cos17.img` | Stock boot image for `magiskboot` repack (ignored if `ANYKERNEL_ONLY=1`) |
| `LLVM_BIN` | Auto-detected Clang 20 path | Override path to `clang` / `ld.lld` / `llvm-ar` (version 20.x) |
| `DEVICE_NAME` | `Oplus_SM8650-COS17.0.1.200` | Output filename prefix for built artifacts |
| `CUSTOM_SUFFIX` | `android14-11-o-gfa18a61ca1b1` | Vermagic suffix appended after `6.1.157-` |
| `STOCK_TIMESTAMP` | `Sun Oct 18 09:41:36 UTC 2026` | `KBUILD_BUILD_TIMESTAMP` embedded in kernel banner |
| `ANYKERNEL_ONLY` | `0` | Set `1` to build AnyKernel3 `.zip` only (no stock `boot.img` needed) |
| `OFFLINE_PATCHES` | `0` | Set `1` to keep local `susfs4oki` without fetching upstream updates |
| `AUDIT_DIR` | `$WORKSPACE/cos17_ota_audit` | Optional directory containing OTA `.ko` import/export JSON manifests for Gate 6 |

---

## ⚡ Flashing Guide

> [!WARNING]
> Unlocking your bootloader and flashing custom kernels carries inherent risk. Always keep a verified copy of your stock `boot.img` handy for recovery via `fastboot flash boot boot_stock.img`.

### Method 1 — AnyKernel3 `.zip` *(Recommended for All Supported Oplus SM8650 Devices)*
1. Transfer `Anykernel3-SnowKernel-*-SukiSU-Nova-v3.0.0-Pro-Clang20.zip` to your device.
2. Flash directly via **SukiSU-Nova Manager**, **Kernel Flasher**, or Custom Recovery (TWRP/OrangeFox).
3. Reboot and enjoy.

### Method 2 — Fastboot `boot.img` *(Reference Realme GT6 `17.0.1.200` Only)*
```bash
adb reboot bootloader
fastboot flash boot boot_SnowKernel_*_SukiSU_Nova_v3.0.0_Pro_Clang20.img
fastboot reboot
```

### Recommended Companion Stack
- **Root Manager:** [SukiSU-Nova Manager v3.0.0](https://github.com/SukiSU-Nova/SukiSU-Nova/releases) (`arm64-v8a`).
- **Metamodule:** NoMount Suite (`v1.3.221+`) for hookless module mounting and WebUI path-hiding rules.

---

## 🔧 Troubleshooting & Tuning Tips

| Symptom | Cause | Quick Fix |
| :--- | :--- | :--- |
| **Lag inside SukiSU-Nova Manager UI only** | Real-time `LiquidGlass` / `RenderEffect` blur in Miuix + ColorOS locking sideloaded apps to `60Hz` | Disable **Blur / Liquid Glass** in SukiSU-Nova Appearance settings, and set SukiSU-Nova to **120Hz** in ColorOS *App-specific refresh rate* |
| **Want stock UFS I/O scheduler instead of ADIOS** | `CONFIG_MQ_IOSCHED_DEFAULT_ADIOS=y` enables ADIOS 4 by default | Hot-switch without rebooting (root): `for d in /sys/block/sd*/queue/scheduler; do echo none > "$d" 2>/dev/null; done` (or `mq-deadline`) |
| **Bootloop on another Oplus device** | Mismatched GKI version (`6.6`/`5.15`), MediaTek SoC, or flashed a wrong-device `boot.img` | Flash stock `boot.img` via `fastboot`; use AnyKernel3 `.zip` only on `SM8650` `6.1.157` devices |
| **Build fails with toolchain error** | Clang 17 or missing `pahole` / `aarch64-linux-gnu-gcc` | Re-run `bash scripts/setup_linux_env.sh` and verify `clang --version` reports `20.x` |

---

## 📂 Repository Structure

```text
SnowKernel-Oplus/
├── assets/
│   └── banner.svg                        # Custom vector banner (Dark & Light mode)
├── scripts/
│   ├── setup_linux_env.sh                # Automated Linux env & Clang 20 bootstrap (Ubuntu/Debian/Arch)
│   └── build_snowkernel_cos17.sh         # Multi-Oplus ColorOS 17 build + 6-Gate verifier
├── AnyKernel3/                           # SnowKernel-branded AnyKernel3 template (GKI 6.1.157)
├── patches/
│   └── cctv18_patches/                   # LZ4 v1.10.0 ARMv8 ASM + ZSTD 1.5.7 zRAM patches
├── tools/
│   └── magiskboot                        # Static x86_64 ELF binary for Android boot repack
├── CHANGELOG.md
├── LICENSE                               # GPL-2.0
└── README.md
```

---

## 🙏 Credits & Upstream Projects

- **Kernel Base:** [OnePlusOSS/android_kernel_common_oneplus_sm8650](https://github.com/OnePlusOSS/android_kernel_common_oneplus_sm8650)
- **Root Engine:** [SukiSU-Nova](https://github.com/SukiSU-Nova/SukiSU-Nova)
- **SuSFS for OKI / GKI 6.1:** [cctv18/susfs4oki](https://github.com/cctv18/susfs4oki) & [simonpunk/susfs4ksu](https://gitlab.com/simonpunk/susfs4ksu)
- **NoMount Stack, ColorOS 17 KABI/SCX Fixes, 6.1 CVEs, BBRv3 & ADIOS:** [Bouteillepleine/kernel_patches](https://github.com/Bouteillepleine/kernel_patches)
- **zRAM LZ4 ASM / ZSTD Patches & Baseband Guard:** [cctv18](https://github.com/cctv18/Baseband-guard)
- **AnyKernel3:** [osm0sis/AnyKernel3](https://github.com/osm0sis/AnyKernel3)
- **MagiskBoot:** [topjohnwu/Magisk](https://github.com/topjohnwu/Magisk)

---

<p align="center">
  <sub>Made with ❄️ for the Oplus ColorOS 17 community &bull; Licensed under <a href="LICENSE">GPL-2.0</a></sub>
</p>
