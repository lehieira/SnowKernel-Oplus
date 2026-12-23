<p align="center">
  <img src="assets/banner.svg" alt="SnowKernel — Oplus Flagship Suite (SM8650 · SM8750 · SM8850)" width="100%" />
</p>

<p align="center">
  <img src="https://img.shields.io/badge/SM8650-8%20Gen%203%20%C2%B7%20GKI%206.1.157-059669?style=for-the-badge&logo=linux&logoColor=white" alt="SM8650 6.1.157" />
  <img src="https://img.shields.io/badge/SM8750-8%20Elite%20%C2%B7%20GKI%206.6-0EA5E9?style=for-the-badge&logo=linux&logoColor=white" alt="SM8750 6.6" />
  <img src="https://img.shields.io/badge/SM8850-8%20Elite%20Gen%205%20%C2%B7%20GKI%206.12-7C3AED?style=for-the-badge&logo=linux&logoColor=white" alt="SM8850 6.12" />
  <img src="https://img.shields.io/badge/OS-ColorOS%2017%20%2F%20Oplus-2563EB?style=for-the-badge&logo=android&logoColor=white" alt="ColorOS 17 Oplus" />
  <img src="https://img.shields.io/badge/Root-SukiSU--Nova%20v3.0.0-4F46E5?style=for-the-badge" alt="SukiSU-Nova v3.0.0" />
  <img src="https://img.shields.io/badge/Stealth-NoMount%20%2B%20SuSFS%20v2.4.0-0891B2?style=for-the-badge" alt="NoMount and SuSFS v2.4.0" />
</p>

<p align="center">
  <b>Production-hardened, KMI-safe custom GKI kernel suite for Oplus (OPPO / OnePlus / Realme) Snapdragon Flagships — spanning <code>SM8650 (6.1)</code>, <code>SM8750 (6.6)</code>, and <code>SM8850 (6.12)</code>.</b>
</p>

<p align="center">
  <a href="https://github.com/lehieira/SnowKernel-Oplus/releases/latest"><b>⬇️ Prebuilt Releases</b></a> &bull;
  <a href="#-tri-generation-compatibility-matrix">Compatibility</a> &bull;
  <a href="#-key-features">Features</a> &bull;
  <a href="#-architecture">Architecture</a> &bull;
  <a href="#-6-gate-verification">Verification</a> &bull;
  <a href="#-building-from-source">Build Guide</a> &bull;
  <a href="#-flashing-guide">Flashing</a> &bull;
  <a href="#-troubleshooting">Troubleshooting</a> &bull;
  <a href="#-credits">Credits</a>
</p>

---

**SnowKernel-Oplus** unifies three generations of **OPPO / OnePlus / Realme** Snapdragon flagship GKI kernels under one cohesive security, stealth, and performance stack — combining **SukiSU-Nova v3.0.0**, dual-layer stealth (**NoMount Prism + SuSFS v2.4.0 Hardened**), **clean `/proc/config.gz` spoofing**, **fuzz-0 Linux CVE backports**, **Baseband Guard**, **BBRv3**, **ADIOS I/O**, and **LZ4 v1.10.0 / ZSTD 1.5.7** with automated KMI/ABI verification gates.

---

## 📱 Tri-Generation Compatibility Matrix

> [!IMPORTANT]
> **Each Snapdragon generation requires its matching GKI branch — never cross-flash kernels between `6.1`, `6.6`, and `6.12`:**
> - **AnyKernel3 `.zip`** preserves your device's stock ramdisk, boot header, and DTB — recommended across Oplus models sharing the same SoC and GKI sublevel.
> - **Fastboot `boot.img`** is strictly **device & firmware specific**. Never flash another model's `boot.img` onto your device.

| Platform | Target Oplus Flagships | Build & Toolchain | Status |
| :--- | :--- | :--- | :---: |
| **Snapdragon 8 Gen 3**<br>`SM8650` · `6.1.157` | **Realme GT6** *(Ref: COS `17.0.1.200`)*, OnePlus 12, OnePlus 13R / Ace 5, Ace 3 Pro, OPPO Find X7 Ultra | Clang 20.1.8<br>[SM8650 Script](scripts/build_snowkernel_cos17.sh) | ✅ **HW Tested**<br><sub>6/6 Gates</sub> |
| **Snapdragon 8 Elite**<br>`SM8750` · `6.6.118 / .89` | **OnePlus 13 (`PJZ110`)** *(Ref: COS `17.0.2.300`)*, 13T / 13S, Ace 5 Pro, Realme GT7 Pro, Find X8 Ultra / N5 | Clang 18 *(auto)*<br>[SM8750 Script](scripts/build_snowkernel_sm8750.sh) | 🧪 **6/6 Gates**<br><sub>Needs HW Test</sub> |
| **Snapdragon 8 Elite Gen 5**<br>`SM8850` · `6.12.69 / .58 / .38 / .23` | **OnePlus Ace 7 Pro (`PMS110`)** *(Ref: COS `17.0.2.301`)*, OnePlus 15, Ace 6T, Pad 3 Pro, GT8 Pro, Find X9 Ultra | Clang 19 + Rust 1.82<br>[SM8850 Script](scripts/build_snowkernel_sm8850.sh) | 🧪 **6/6 Gates**<br><sub>Needs HW Test</sub> |

> ❌ **Incompatible (Do NOT flash):** `SM8550` (`5.15`) and MediaTek Dimensity devices use non-matching GKI/KMI trees.
> 📦 **Prebuilt Downloads:** Grab `AnyKernel3.zip` & device-specific `boot.img` builds from [**GitHub Releases (`v1.2.0-cos17.0.2`)**](https://github.com/lehieira/SnowKernel-Oplus/releases/latest).

> [!WARNING]
> **Community Testing Notice (`SM8750` & `SM8850`):**
> The maintainer only owns an `SM8650` device. Both **`SM8750 (6.6.118 · PJZ110)`** and **`SM8850 (6.12.69 · PMS110)`** builds have passed **all 6/6 automated verification gates** (including `0 KMI CRC changed`, `0 duplicate exports`, and Live OTA `.ko` audits across 1,082 & 1,069 stock modules), **but have not yet been tested on physical SM8750/SM8850 hardware**.
> - Test safely first with temporary boot (`fastboot boot boot_SnowKernel_*.img`) and always keep your stock `boot.img` backup ready.
> - **Boot reports, `dmesg`/`pstore` logs, and Pull Requests are warmly welcome!**

> [!CAUTION]
> Always check your device's exact kernel version string before choosing a target or flashing AnyKernel3:
> ```bash
> uname -r
> # SM8650 example: 6.1.157-android14-11-o-...
> # SM8750 example: 6.6.118-android15-8-...  (or 6.6.89-...)
> # SM8850 example: 6.12.69-android16-6-...  (or 6.12.58 / 6.12.38 / 6.12.23)
> ```
> Always back up your stock `boot.img` and `init_boot.img` before flashing.

---

## ✨ Key Features

### 🥷 Shared SnowKernel Pro Stack (`6.1` · `6.6` · `6.12`)
| Layer | Component | Highlights |
| :--- | :--- | :--- |
| **Root Core** | **SukiSU-Nova `v3.0.0`** (`builtin-new`) | Built-in KernelSU engine with LSM security hooks, `CONFIG_KSU_FEATURE_ADBROOT=y`, Kernel Extension Center, and NyaZygisk support. |
| **VFS Stealth** | **NoMount Prism** (`CONFIG_NOMOUNT=y`) + `_hook` / `_ghost` / `_pathhide` | Hookless VFS redirection with clean `/proc/mounts`, memory/map hiding (`maps`, `smaps`, `pagemap`, `mincore`, `statm`), `statfs`/`statmount`/`getpriority` cloaking, verified via `apply_nomount_stack.sh verify` & `assert-config`. |
| **Kernel Stealth** | **SuSFS `v2.4.0` Hardened** (`susfs4oki`) | Branches `oki-android14-6.1`, `oki-android15-6.6`, and `oki-android16-6.12` surgically reconciled on top of NoMount (`susfs_patch_surgery.py` + `assert_guard_sites.py`). Debug logs, `PRIORITY_UID_FILTER`, and `KPM` disabled. |
| **Config Cloak** | **Clean `/proc/config.gz` Spoof** | Redirects `IKCONFIG` (`config_data`) to a clean pre-patch `stock_defconfig` with zero root/custom config markers. |
| **Security** | **CVE Backports + Baseband Guard** | Fuzz-0 Linux `6.1`/`6.6`/`6.12` CVE backports + `unicode_bypass_fix_6.1+` + `ktime_get_warn_once` + native **Baseband Guard (`CONFIG_BBG=y`)** in `CONFIG_LSM`. |
| **I/O, Net & zRAM** | **BBRv3 + ADIOS + LZ4/ZSTD** | **BBRv3** (KMI-safe per-socket ctx `0003`) + `FQ`/`FQ_CODEL`/`CAKE` + `TTL`/`HL` + `IPSet`, **ADIOS I/O** (`6.1`/`6.6`/`6.12`, toggleable via `ENABLE_ADIOS=0|1`), and **LZ4 v1.10.0 + ZSTD 1.5.7**. |

### 🛡️ Platform-Specific Highlights
- **`SM8650 (6.1.157)` ColorOS 17 Critical Fixes:** `task_struct` KABI slot reorder (`2=dmabuf_info`, `3=sched_prop`, `4=scx`), duplicate `EXPORT_SYMBOL_GPL(test_task_ux)` removal, `p->scx` memory leak fix, 4 Android 17 Kconfig flags (`IPC_NS`, `POSIX_MQUEUE`, `POSIX_MQUEUE_SYSCTL`, `UDMABUF`), 120Hz Asymmetric Schedutil (`20ms`), 10× stock `CONFIG_OPLUS_*` flags, L1 constant-time `susfs_sus_types_fast`, `fake_status` + `dirty_edges` + `1x` timing equalisation, and KMI-safe LZ4 ARMv8 ASM visibility (`0x4f4d78c5` / `0xc7c1107a`).
- **`SM8750 (6.6.118 / 6.6.89)` 8 Elite Hardening:** Built on `cctv18/android_kernel_common_oneplus_sm8750` (OnePlus 13 OKI base with stock `CONFIG_HMBIRD_SCHED=y` & Oplus F2FS), auto-fetches AOSP **Clang 18 (`r510928`)** + `build-tools`, integrates `6.6` NoMount Prism + `oki-android15-6.6` SuSFS (auto-deduplicating `show_smaps_rollup` Case 4 hunks for `6.6.118+`), built-in **ADIOS `v3.1.6`**, **BBRv3**, **BBG**, `18` fuzz-0 `6.6` CVEs, KMI-pure stock `-O3` LZ4/ZSTD (`ENABLE_ZRAM_PATCH=0` by default to keep `0 CRC changed`), false `kernel_dtb` split guard on Header v4 repack, and glibc `2.43+` C23 `libbpf` compatibility.
- **`SM8850 / SM8845 (6.12.69 / .58 / .38 / .23)` 8 Elite Gen 5 Hardening:** Defaults to exact **`6.12.69`** (`android16-6.12-2026-03` for ColorOS `17.0.2.301`), auto-fetches AOSP **Clang 19 (`r536225`) + Rust `v1.82.0`** + `build-tools` (`CONFIG_RUST=y`, `CONFIG_ANDROID_BINDER_IPC_RUST=m`), enforces **`KBUILD_GENDWARFKSYMS_STABLE=1`** + `-fdebug-prefix-map` (critical for Google Kleaf `gendwarfksyms --stable` KMI CRCs!), strips `-g0` from `ksu.o` for DWARF unit generation, preserves all 26 `LZ4_*`/`zstd_*` KMI CRCs required by `system_dlkm/zram.ko`, removes false `kernel_dtb` splits on repack, and audits all `10,235` symbols in `gki/aarch64/abi.stg`.

---

## 🧩 Architecture

```mermaid
flowchart LR
    subgraph Targets["Tri-Generation Oplus Kernel Sources"]
        S86["SM8650 · 8 Gen 3\nOnePlusOSS 6.1.157\nClang 20.1.8"]
        S87["SM8750 · 8 Elite\nOplus OKI 6.6.118 / 6.6.89\nAOSP Clang 18"]
        S88["SM8850 · 8 Elite Gen 5\nGKI 6.12.69 / .58 / .38 / .23\nClang 19 + Rust 1.82.0"]
    end

    subgraph Stack["Unified SnowKernel Pro Stack"]
        Stealth["SukiSU-Nova v3.0.0\nNoMount Prism + SuSFS v2.4.0\nClean /proc/config.gz Spoof"]
        Hardening["Fuzz-0 Linux CVEs\nBaseband Guard (LSM)\nBBRv3 + ADIOS + LZ4/ZSTD"]
    end

    subgraph Gates["Automated Verification & Packaging"]
        Verify["6-Gate Verification\nKMI ABI CRC (0 changed)\nLive OTA .ko Audit · IKCONFIG"]
        Out["AnyKernel3 .zip (Multi-Oplus)\n+ Optional Fastboot boot.img"]
    end

    S86 --> Stealth
    S87 --> Stealth
    S88 --> Stealth
    Stealth --> Hardening --> Verify --> Out
```

---

## ✅ 6-Gate Verification

Every release across **SM8650**, **SM8750**, and **SM8850** passes all **6 automated post-build gates**, including live symbol & CRC audits against every `.ko` module extracted from real ColorOS 17 OTAs (`vendor_boot` + `vendor_dlkm` + `system_dlkm`):

| Gate | SM8650 · `6.1.157`<br><sub>Realme GT6 `17.0.1.200`</sub> | SM8750 · `6.6.118`<br><sub>OnePlus 13 `17.0.2.300`</sub> | SM8850 · `6.12.69`<br><sub>Ace 7 Pro `17.0.2.301`</sub> |
| :--- | :--- | :--- | :--- |
| **1 · KMI ABI CRC** | `8,435 / 8,765` · **`0` changed** | `8,980 / 9,197` · **`0` changed** | `9,828 / 10,235` · **`0` changed** |
| **2 · KASAN & Exports** | `kasan_flag` OK · `test_task_ux` clean · KABI slot 2 OK | `kasan_flag` OK · `test_task_ux` clean | `kasan_flag` OK · `test_task_ux` clean |
| **3 · `Image` Size** | `35.40 MB` (`37,124,608 B`) | `35.68 MB` (`37,411,328 B`) | `40.23 MB` (`42,187,264 B`) |
| **4 · Stock Vermagic** | ✅ Exact match + timestamp | ✅ Exact match + timestamp | ✅ Exact match + timestamp |
| **5 · `/proc/config.gz`** | ✅ Clean stock (`0` markers) | ✅ Clean stock (`0` markers) | ✅ Clean stock (`0` markers) |
| **6 · Live OTA `.ko`** | **`1,049 / 1,055`** · `0` dup · `0` mismatch | **`1,080 / 1,082`** · `0` dup · `0` mismatch | **`1,068 / 1,069`** · `0` dup · `0` mismatch |

<details>
<summary>🔍 <b>Exact Verified Vermagic Strings, Timestamps & Gate 6 Module Notes</b> (click to expand)</summary>

**Exact Gate 4 Vermagic & Build Timestamps:**
- **SM8650 (`6.1.157`):** `6.1.157-android14-11-o-gfa18a61ca1b1` · `Sun Oct 18 09:41:36 UTC 2026` (`build-user@build-host`)
- **SM8750 (`6.6.118`):** `6.6.118-android15-8-ge10635625ae9-abogki577807702-4k` · `Fri Oct 23 14:59:05 UTC 2026` (`kleaf@build-host`)
- **SM8850 (`6.12.69`):** `6.12.69-android16-6-gb1d12d482d76-ab16966461-4k` · `Wed Nov 18 12:14:59 UTC 2026` (`kleaf@build-host`)

**Gate 6 Live `.ko` Audit Notes (`0` duplicate exports & `0` CRC mismatches across all 3 platforms):**
- **SM8650 (`1,049 / 1,055`):** 3 closed-source Oplus pairs (`oplus_bsp_sched_ext.ko`, `oplus_bsp_mm_ermreclaimd.ko`, `oplus_bsp_game_opt_oki.ko`) depend on proprietary HMBird/MGLRU hooks absent from `OnePlusOSS 7a7ae28e849b`. All `120/120` `system_dlkm` and hardware drivers match 100%.
- **SM8750 (`1,080 / 1,082`, `3,907 / 3,908` syms):** Only 1 closed-source Oplus vendor hook (`__tracepoint_android_vh_mm_get_zone_mark`) on `oplus_bsp_zram_opt.ko`. All `96/96` `system_dlkm` modules match 100% CRC.
- **SM8850 (`1,068 / 1,069`, `4,255 / 4,271` syms):** `100%` `vendor_boot` (`506/506`), `100%` `vendor_dlkm` (`460/460`), and `system_dlkm/zram.ko` (`26/26` LZ4/ZSTD symbols) match 100% CRC. Only `system_dlkm/rust_binder.ko` differs on Rust v0 crate-hash from Google's internal `rustc` tag; built-in C Binder (`CONFIG_ANDROID_BINDER_IPC=y`) handles IPC natively.

</details>

---

## 🛠️ Building from Source

### Host Requirements
- **OS:** Ubuntu 24.04 / 26.04 LTS, Debian 12 / 13, or Arch / CachyOS / Manjaro (`x86_64`) — native Linux or WSL2.
- **Filesystem:** Case-sensitive Linux filesystem (`ext4`, `btrfs`, `xfs`) with **>= 20 GB** free per target SoC (never build on NTFS/FAT32).
- **RAM:** >= 8 GB (`16 GB` or swap/zRAM recommended, especially for `6.12` Rust builds).

### Step 1 — Clone & Bootstrap Workspace
```bash
git clone https://github.com/lehieira/SnowKernel-Oplus.git
cd SnowKernel-Oplus
bash scripts/setup_linux_env.sh
```
> Pass `TARGET_SOC=sm8650`, `sm8750`, or `sm8850` if you only want to bootstrap one platform (default: `all`). Do not run with `sudo bash`.

### Step 2 — Build for Your Target Snapdragon Generation

#### 1. Snapdragon 8 Gen 3 (`SM8650` · `6.1.157` · Clang 20)
```bash
# Universal Oplus AnyKernel3 .zip (no stock boot.img needed)
ANYKERNEL_ONLY=1 bash ~/kernel_workspace/build_snowkernel_cos17.sh

# Full build (Fastboot boot.img + AnyKernel3 .zip)
# Place stock boot.img at ~/kernel_workspace/stock/boot_stock_cos17.img
bash ~/kernel_workspace/build_snowkernel_cos17.sh
```

#### 2. Snapdragon 8 Elite (`SM8750` · `6.6.118` / `6.6.89` · Auto AOSP Clang 18)
```bash
# Latest 6.6.118 (default)
KERNEL_SUBLEVEL=118 bash ~/kernel_workspace/build_snowkernel_sm8750.sh

# Or 6.6.89
KERNEL_SUBLEVEL=89 bash ~/kernel_workspace/build_snowkernel_sm8750.sh
```

#### 3. Snapdragon 8 Elite Gen 5 (`SM8850` / `SM8845` · `6.12.69` / `.58` / `.38` / `.23` · Auto Clang 19 + Rust 1.82)
```bash
# Latest ColorOS 17.0.2 GKI 6.12.69 (default — OnePlus Ace 7 Pro PMS110)
KERNEL_SUBLEVEL=69 bash ~/kernel_workspace/build_snowkernel_sm8850.sh

# SM8850 / Pad 3 Pro 6.12.58
KERNEL_SUBLEVEL=58 bash ~/kernel_workspace/build_snowkernel_sm8850.sh

# SM8845 / OnePlus Ace 6T 6.12.38
KERNEL_SUBLEVEL=38 bash ~/kernel_workspace/build_snowkernel_sm8850.sh

# SM8850 / OnePlus 15 6.12.23
KERNEL_SUBLEVEL=23 bash ~/kernel_workspace/build_snowkernel_sm8850.sh
```

### Shared Build Configuration Variables

| Variable | Default | Description |
| :--- | :--- | :--- |
| `KERNEL_SUBLEVEL` | `118` (`SM8750`) / `69` (`SM8850`) | Select target kernel sublevel (`SM8750`: `118`/`89`; `SM8850`: `69`/`58`/`38`/`23`) |
| `DEVICE_NAME` | Target-specific label | Output filename prefix for built `.zip` and `.img` artifacts |
| `CUSTOM_SUFFIX` | Target stock vermagic suffix | Override suffix after `6.x.y-` to match your exact `uname -r` |
| `STOCK_TIMESTAMP` | Target stock timestamp | Override `KBUILD_BUILD_TIMESTAMP` |
| `ANYKERNEL_ONLY` | `0` (`SM8650`) / `1` (`SM8750`/`SM8850`) | Set `1` for AnyKernel3 `.zip` only; set `0` + `STOCK_BOOT=...` to also repack `boot.img` |
| `ENABLE_ADIOS` | `1` *(SM8750/SM8850)* | Set `0` to keep stock UFS I/O scheduler (`none`/`mq-deadline`) instead of ADIOS |
| `ENABLE_BBR3` | `1` *(SM8750/SM8850)* | Set `0` to keep stock `cubic` TCP congestion control |
| `ENABLE_ZRAM_PATCH` | `0` *(SM8750/SM8850)* | Kept `0` by default to preserve locked GKI `LZ4_*`/`zstd_*` KMI CRCs (`0 CRC changed`) & `system_dlkm/zram.ko` on `6.12` |
| `ENABLE_NOMOUNT` | `1` *(SM8750/SM8850)* | Set `0` to build a lighter SuSFS-only kernel without NoMount Prism |
| `ENABLE_SUSFS` | `1` *(SM8750/SM8850)* | Toggle SuSFS `v2.4.0` integration |
| `AUDIT_DIR` | Target OTA audit folder | Optional directory with `vmlinux_imports.json` & `ko_exports.json` to enable Gate 6 Live `.ko` Audit |
| `OFFLINE_PATCHES` | `0` | Set `1` to keep local `susfs4oki` without fetching upstream commits |

---

## ⚡ Flashing Guide

> [!WARNING]
> Unlocking your bootloader and flashing custom kernels carries inherent risk. Always keep a verified backup of your stock `boot.img` for instant recovery via `fastboot flash boot boot_stock.img`.

### Method 1 — AnyKernel3 `.zip` *(Recommended for All Supported Oplus Devices)*
1. Transfer the built `Anykernel3-SnowKernel-*.zip` matching your SoC & kernel version (`6.1` / `6.6` / `6.12`) to your device.
2. Flash via **SukiSU-Nova Manager**, **Kernel Flasher**, or Custom Recovery (TWRP / OrangeFox).
3. Reboot.

### Method 2 — Fastboot `boot.img` *(Device-Specific Only)*
```bash
adb reboot bootloader
fastboot flash boot boot_SnowKernel_*.img
fastboot reboot
```

### Recommended Companion Stack
- **Root Manager:** [SukiSU-Nova Manager v3.0.0](https://github.com/SukiSU-Nova/SukiSU-Nova/releases) (`arm64-v8a`).
- **Metamodule:** NoMount Suite (`v1.3.221+`) for hookless VFS module mounting & WebUI rules.

---

## 🔧 Troubleshooting & Tuning Tips

| Symptom | Cause | Quick Fix |
| :--- | :--- | :--- |
| **Lag inside SukiSU-Nova Manager UI only** | Real-time `LiquidGlass` / `RenderEffect` blur in Miuix + ColorOS locking sideloaded apps to `60Hz` | Disable **Blur / Liquid Glass** in SukiSU-Nova Appearance settings, and set SukiSU-Nova to **120Hz** in ColorOS *App-specific refresh rate* |
| **Prefer stock UFS I/O scheduler over ADIOS** | ADIOS is set as default block scheduler | Hot-switch without rebooting (root): `for d in /sys/block/sd*/queue/scheduler; do echo none > "$d" 2>/dev/null; done` (or rebuild with `ENABLE_ADIOS=0`) |
| **Bootloop on another Oplus device** | Flashed mismatched GKI version (`6.1` vs `6.6` vs `6.12`) or wrong-device `boot.img` | Restore stock `boot.img` via `fastboot`; match `uname -r` and use AnyKernel3 `.zip` |
| **SM8850 `6.12` Rust pre-check fails** | Missing `libdw-dev`, `bindgen`, or `LIBCLANG_PATH` | Run `bash scripts/setup_linux_env.sh` and let `build_snowkernel_sm8850.sh` auto-fetch Clang 19 + Rust 1.82.0 |

---

## 📂 Repository Structure

```text
SnowKernel-Oplus/
├── assets/
│   └── banner.svg                        # Tri-generation vector banner (Dark & Light mode)
├── scripts/
│   ├── setup_linux_env.sh                # Multi-SoC Linux env bootstrap (Ubuntu/Debian/Arch)
│   ├── build_snowkernel_cos17.sh         # SM8650 (8 Gen 3 · GKI 6.1.157 · Clang 20 + 6 Gates)
│   ├── build_snowkernel_sm8750.sh        # SM8750 (8 Elite · GKI 6.6.118 / 6.6.89 · Clang 18)
│   └── build_snowkernel_sm8850.sh        # SM8850 (8 Elite Gen 5 · GKI 6.12.69/.58/.38/.23 · Clang 19 + Rust)
├── AnyKernel3/                           # SnowKernel-branded AnyKernel3 template
├── patches/
│   ├── cctv18_patches/zram_patch/        # SM8650 (6.1) LZ4 v1.10.0 ARMv8 ASM + ZSTD 1.5.7
│   ├── sm8750/zram_patch/                # SM8750 (6.6) LZ4 v1.10.0 ARMv8 ASM + ZSTD 1.5.7
│   └── sm8850/zram_patch/                # SM8850 (6.12) LZ4 v1.10.0 + ZSTD 1.5.7
├── tools/
│   └── magiskboot                        # Static x86_64 ELF binary for Android boot repack
├── CHANGELOG.md
├── LICENSE                               # GPL-2.0
└── README.md
```

---

## 🙏 Credits & Upstream Projects

- **SM8650 Kernel Base:** [OnePlusOSS/android_kernel_common_oneplus_sm8650](https://github.com/OnePlusOSS/android_kernel_common_oneplus_sm8650)
- **SM8750 & SM8850 Oplus OKI Trees, zRAM Patches & Toolchains:** [cctv18/oppo_oplus_realme_sm8750](https://github.com/cctv18/oppo_oplus_realme_sm8750), [cctv18/oppo_oplus_realme_sm8850](https://github.com/cctv18/oppo_oplus_realme_sm8850) & [cctv18/oneplus_sm8650_toolchain](https://github.com/cctv18/oneplus_sm8650_toolchain)
- **Root Engine:** [SukiSU-Nova](https://github.com/SukiSU-Nova/SukiSU-Nova)
- **SuSFS for OKI (`6.1` · `6.6` · `6.12`):** [cctv18/susfs4oki](https://github.com/cctv18/susfs4oki) & [simonpunk/susfs4ksu](https://gitlab.com/simonpunk/susfs4ksu)
- **NoMount Stack, KABI/SCX Fixes, Multi-Version CVEs, BBRv3 & ADIOS:** [Bouteillepleine/kernel_patches](https://github.com/Bouteillepleine/kernel_patches)
- **Baseband Guard:** [cctv18/Baseband-guard](https://github.com/cctv18/Baseband-guard)
- **AnyKernel3:** [osm0sis/AnyKernel3](https://github.com/osm0sis/AnyKernel3)
- **MagiskBoot:** [topjohnwu/Magisk](https://github.com/topjohnwu/Magisk)

---

<p align="center">
  <sub>Made with ❄️ for the Oplus ColorOS 17 community (8 Gen 3 · 8 Elite · 8 Elite Gen 5) &bull; Licensed under <a href="LICENSE">GPL-2.0</a></sub>
</p>
