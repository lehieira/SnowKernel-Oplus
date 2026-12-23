# Changelog

All notable changes to **SnowKernel-Oplus** are documented in this file.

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
