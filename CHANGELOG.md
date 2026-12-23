# Changelog

All notable changes to **SnowKernel-Oplus** are documented in this file.

## [v1.2.0-cos17.0.2] — 2026-12-23

### Added
- **ColorOS `17.0.2` Real-OTA Verified Builds & 6-Gate Live `.ko` Audits (`SM8750` & `SM8850`):**
  - **OnePlus 13 (`PJZ110` · SM8750 · `6.6.118` · ColorOS `17.0.2.300`)**: Passed **6/6 Gates** — `8,980 / 9,197` KMI ABI symbols (`0 CRC changed`), exact stock vermagic & timestamp, clean `/proc/config.gz`, and `1,080 / 1,082` live OTA `.ko` modules (`0` duplicate exports, `0` CRC mismatch, `3,907/3,908` symbols).
  - **OnePlus Ace 7 Pro (`PMS110` · SM8850 · `6.12.69` · ColorOS `17.0.2.301`)**: Added `KERNEL_SUBLEVEL=69` (`android16-6.12-2026-03`) as default in `scripts/build_snowkernel_sm8850.sh` and passed **6/6 Gates** — `9,828 / 10,235` KMI ABI symbols via `gki/aarch64/abi.stg` (`0 CRC changed`), exact stock vermagic & timestamp, clean `/proc/config.gz`, and `1,068 / 1,069` live OTA `.ko` modules (`0` duplicate exports, `0` CRC mismatch, `100%` `vendor_boot`/`vendor_dlkm` & `zram.ko`).
  - Both `build_snowkernel_sm8750.sh` and `build_snowkernel_sm8850.sh` now include automated Gate 6 Live OTA `.ko` Audit hooks (`AUDIT_DIR`).

### Fixed
- **CRITICAL (`SM8850` Linux `6.12`):** Exported **`KBUILD_GENDWARFKSYMS_STABLE=1`** and `-fdebug-prefix-map` / `-fmacro-prefix-map` / `-ffile-prefix-map` so `gendwarfksyms --stable` matches Google Kleaf CRCs (`module_layout`, `kmalloc_caches`, `_dev_info`, `seq_write`, `skb_*`) — fixing 2,837 struct-CRC mismatches.
- **CRITICAL (`SM8750` & `SM8850` Boot Repack):** Added `rm -f kernel_dtb` after `magiskboot unpack` + byte-exact `header.kernel_sz == Image` assertion to eliminate false FDT splits on pure GKI Header v4 `boot.img` images.
- **CRITICAL (KMI ABI Purity):** Defaulted `ENABLE_ZRAM_PATCH=0` on `6.6`/`6.12` so `LZ4_stream_t`/`ZSTD_CCtx_s` remain KMI-pure (`0 CRC changed` across all 10 locked symbols and `100%` compatibility with `system_dlkm/zram.ko` on `6.12`).
- **Vermagic Precision (`6.6` & `6.12`):** Set `export LOCALVERSION=""` and stripped `scm_version --short` so `scripts/setlocalversion` never appends a trailing `+` to `uname -r`.
- **SukiSU-Nova + NoMount + SuSFS Synergy (`6.6.118` & `6.12.69`):**
  - Switched `_hook` integration to direct kernel-side patches + guarded duplicate `setprocattr`/`inode_setxattr` LSM hooks in `KernelSU/kernel/hook/lsm_hooks_list.c`.
  - Auto-deduplicated `show_smaps_rollup` Case 4 hunks (`#6` vs `#7`) in `50_add_susfs_in_gki-android15-6.6.patch` for fuzz-0 reconciliation on `6.6.118+`.
  - Stripped `-g0` from `KernelSU/kernel/Makefile` on Linux `6.12` so `CONFIG_GENDWARFKSYMS` can read DWARF units for `ksu.o` (DWARF is stripped from the final raw `Image`).
  - Kept `HOSTCC="clang"` as a single token for `rust/Makefile` (`-C linker=$(HOSTCC)`) and wrapped `CC` in a single-token `ccache-clang` helper.
  - Detected built-in `block/adios.c` (`ADIOS v3.1.6`) cleanly and stripped `MQ_IOSCHED_ADIOS` from `stock_defconfig` for clean `/proc/config.gz` spoofing.
  - Added host-tool compatibility patch in `tools/lib/bpf/Makefile` for glibc `2.43+` C23 `const`-preserving `strchr()`.

## [v1.1.0-multi-soc] — 2026-12-23

### Added
- **Snapdragon 8 Elite (`SM8750` · `android15-6.6`) Support:**
  - Added `scripts/build_snowkernel_sm8750.sh` supporting both **`6.6.118`** (`oneplus/sm8750_b_16.0.0_oneplus_13_6.6.118`) and **`6.6.89`** (`oneplus/sm8750_v_16.0.0_oneplus_13_6.6.89`) via `KERNEL_SUBLEVEL`.
  - Auto-bootstraps AOSP LLVM/Clang 18 (`r510928`) + kernel `build-tools`, integrates SukiSU-Nova `v3.0.0`, NoMount Prism (`6.6`), SuSFS `v2.4.0` (`oki-android15-6.6`), Linux `6.6` CVEs, Baseband Guard, BBRv3 (`android15-6.6` + `0003`), ADIOS `6.6`, clean `/proc/config.gz` spoofing, and `patches/sm8750/zram_patch/` (LZ4 v1.10.0 ARMv8 ASM + ZSTD 1.5.7).
- **Snapdragon 8 Elite Gen 5 (`SM8850` / `SM8845` · `android16-6.12`) Support:**
  - Added `scripts/build_snowkernel_sm8850.sh` supporting **`6.12.58`** (Pad 3 Pro / SM8850), **`6.12.38`** (Ace 6T / SM8845), and **`6.12.23`** (OnePlus 15 / SM8850) via `KERNEL_SUBLEVEL`.
  - Auto-bootstraps AOSP LLVM/Clang 19 (`r536225`) + **Rust `v1.82.0`** + `build-tools` with full `CONFIG_RUST=y` / `CONFIG_ANDROID_BINDER_IPC_RUST=m` build flags, integrates SukiSU-Nova `v3.0.0`, NoMount Prism (`6.12` including `statmount`/`PAGEMAP_SCAN`), SuSFS `v2.4.0` (`oki-android16-6.12`), Linux `6.12` CVEs, Baseband Guard, BBRv3 (`android16-6.12` + `0003-6.12`), ADIOS `6.12`, clean `/proc/config.gz` spoofing, and `patches/sm8850/zram_patch/` (LZ4 v1.10.0 + ZSTD 1.5.7).
- **Unified Multi-SoC Bootstrap & Presentation:**
  - Upgraded `scripts/setup_linux_env.sh` with `TARGET_SOC=sm8650|sm8750|sm8850|all`, `aria2`/`libdw-dev` support, and staging for all 3 SoCs.
  - Redesigned `assets/banner.svg`, `README.md`, and `AnyKernel3/anykernel.sh` into the **SnowKernel Oplus Flagship Suite (`SM8650 · SM8750 · SM8850`)**.

## [v1.0.0-cos17] — 2026-12-23

### Added
- Initial **Snapdragon 8 Gen 3 (`SM8650` · `android14-6.1` / `6.1.157`)** ColorOS 17 release (verified 6/6 Gates on Realme GT6 ColorOS `17.0.1.200`: `8,435/8,765` KMI symbols · `0 CRC changed`, `1,049/1,055` live `.ko` audit).
- Integrated 3 critical ColorOS 17 `6.1.157` stability fixes (`task_struct` KABI slot reorder, drop duplicate `test_task_ux` export, `p->scx` memory leak fix) and 4 Android 17 Kconfig flags (`IPC_NS`, `POSIX_MQUEUE`, `POSIX_MQUEUE_SYSCTL`, `UDMABUF`).
