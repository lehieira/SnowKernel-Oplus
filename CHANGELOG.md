# Changelog

All notable changes to **SnowKernel — Oplus ColorOS 17 Edition (`GKI 6.1.157`)** are documented in this file.

## [v1.0.0-cos17] — 2026-12-23

### Added
- **ColorOS 17 / Android 17 Bring-up (`Linux 6.1.157`):** Rebased onto `OnePlusOSS/android_kernel_common_oneplus_sm8650` (`oneplus/sm8650_b_16.0.0_oneplus_13r` @ `7a7ae28e849b`).
- **3 Critical `6.1.157` Stability Fixes:**
  - `task_struct` KABI slot reorder (`2=dmabuf_info`, `3=sched_prop`, `4=scx`) preventing ColorOS 17 vendor module bootloops.
  - Dropped duplicate `EXPORT_SYMBOL_GPL(test_task_ux)` in `block/blk-mq.c` (owned by `oplus_bsp_sched_assist.ko`).
  - Restored `kfree(p->scx)` in `sched_ext_free()` and `scx_cancel_fork()` to eliminate per-fork memory leaks.
- **Android 17 Kconfig Set:** Enabled `CONFIG_IPC_NS`, `CONFIG_POSIX_MQUEUE`, `CONFIG_POSIX_MQUEUE_SYSCTL`, and `CONFIG_UDMABUF` in both live kernel and spoofed `/proc/config.gz`.
- **Root & Dual-Layer Stealth:** Integrated **SukiSU-Nova v3.0.0** (`builtin-new`), **NoMount Prism** (`CONFIG_NOMOUNT=y` + `_hook`/`_ghost`/`_pathhide`), and **SuSFS v2.4.0 Hardened** (`susfs4oki` with L1 constant-time `susfs_sus_types_fast`, `fake_status`, `dirty_edges`, `1x` timing equalisation, and clean `/proc/config.gz` spoofing).
- **Security & Performance Stack:** Backported Linux `6.1` CVEs at fuzz `0`, enabled **Baseband Guard** (`CONFIG_BBG=y`), **BBRv3** (with KMI-safe per-socket ctx `0003`) + FQ/FQ_CODEL/CAKE + TTL/HL + IPSet, **ADIOS I/O**, **120Hz Asymmetric Schedutil (20ms)**, **LZ4 v1.10.0 ARMv8 ASM** (KMI-safe visibility preserving CRC `0x4f4d78c5`/`0xc7c1107a`), and **ZSTD 1.5.7**.
- **6-Gate Post-Build Verification:** Added automated KMI CRC check (`8,435/8,765` symbols, `0 CRC changed`), `kasan_flag_enabled`/`test_task_ux`/KABI guard, GKI image size envelope check, vermagic/timestamp check, `/proc/config.gz` cleanliness verification, and live 1,055-`.ko` ColorOS 17 OTA audit (`1,049/1,055` exact CRC match).
- **Multi-Oplus Build Support:** Parameterized `scripts/build_snowkernel_cos17.sh` with `ANYKERNEL_ONLY=1`, `DEVICE_NAME`, `CUSTOM_SUFFIX`, and `STOCK_TIMESTAMP`, plus Ubuntu/Debian/Arch bootstrap in `scripts/setup_linux_env.sh`.
