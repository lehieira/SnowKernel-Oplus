#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# SnowKernel — Oplus Snapdragon 8 Elite Gen 5 (SM8850 / SM8845 · android16-6.12)
# SukiSU-Nova v3.0.0 Pro (NoMount Prism + SuSFS v2.4.0 Hardened)
# Supported Sublevels : 58 (6.12.58 default) | 38 (6.12.38 Ace 6T) | 23 (6.12.23 OP15)
# Toolchain           : AOSP LLVM/Clang 19 (r536225) + Rust v1.82.0 + build-tools
# Upstream Base       : cctv18/android_kernel_common_oneplus_sm8850 & sm8845
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE="${WORKSPACE:-$HOME/kernel_workspace}"
WORKSPACE="$(realpath -m "$WORKSPACE")"
SOC_DIR="$WORKSPACE/sm8850"
BP="$WORKSPACE/bouteille_patches"
OUTPUT_DIR="${OUTPUT_DIR:-$WORKSPACE/output_sm8850}"
OUTPUT_DIR="$(realpath -m "$OUTPUT_DIR")"

KERNEL_SUBLEVEL="${KERNEL_SUBLEVEL:-58}"
case "$KERNEL_SUBLEVEL" in
    58)
        KERNEL_REPO="https://github.com/cctv18/android_kernel_common_oneplus_sm8850.git"
        KERNEL_BRANCH="oneplus/sm8850_b_16.0_pad_3_pro"
        DEFAULT_SUFFIX="android16-5-g8c67d4274c0a-ab14275539-4k"
        ;;
    38)
        KERNEL_REPO="https://github.com/cctv18/android_kernel_common_oneplus_sm8845.git"
        KERNEL_BRANCH="oneplus/sm8845_b_16.0.0_ace_6t"
        DEFAULT_SUFFIX="android16-5-g8c67d4274c0a-ab14275539-4k"
        ;;
    23)
        KERNEL_REPO="https://github.com/cctv18/android_kernel_common_oneplus_sm8850.git"
        KERNEL_BRANCH="oneplus/sm8850_v_16.0.0_oneplus_15"
        DEFAULT_SUFFIX="android16-5-ga8f88ad96df3-ab13929693-4k"
        ;;
    *)
        echo "❌ Unsupported SM8850 KERNEL_SUBLEVEL='$KERNEL_SUBLEVEL' (supported: 58, 38, 23)"
        exit 1
        ;;
esac

DEVICE_NAME="${DEVICE_NAME:-Oplus_SM8850-6.12.${KERNEL_SUBLEVEL}}"
CUSTOM_SUFFIX="${CUSTOM_SUFFIX:-$DEFAULT_SUFFIX}"
STOCK_UNAME="6.12.${KERNEL_SUBLEVEL}-${CUSTOM_SUFFIX}"
STOCK_TIMESTAMP="${STOCK_TIMESTAMP:-Thu Jan 01 00:00:00 UTC 2026}"
ANYKERNEL_ONLY="${ANYKERNEL_ONLY:-1}"
OFFLINE_PATCHES="${OFFLINE_PATCHES:-0}"
ENABLE_NOMOUNT="${ENABLE_NOMOUNT:-1}"
ENABLE_SUSFS="${ENABLE_SUSFS:-1}"
ENABLE_BBR3="${ENABLE_BBR3:-1}"
ENABLE_ADIOS="${ENABLE_ADIOS:-1}"
ENABLE_ZRAM_PATCH="${ENABLE_ZRAM_PATCH:-1}"

STOCK_BOOT="${STOCK_BOOT:-$WORKSPACE/stock/boot_stock_sm8850.img}"
STOCK_BOOT="$(realpath -m "$STOCK_BOOT")"
COMMON="$SOC_DIR/common_6.12.${KERNEL_SUBLEVEL}"
OUT="$COMMON/out"
DEFCONFIG_FILE="$COMMON/arch/arm64/configs/gki_defconfig"
CLANG19_DIR="${CLANG19_DIR:-$SOC_DIR/clang19}"
RUST_DIR="${RUST_DIR:-$SOC_DIR/rust}"
BUILD_TOOLS_DIR="${BUILD_TOOLS_DIR:-$SOC_DIR/build-tools}"
SUSFS_DIR="$WORKSPACE/susfs4oki_6.12"
ZRAM_PATCH_DIR="${ZRAM_PATCH_DIR:-$WORKSPACE/patches/sm8850/zram_patch}"
if [ ! -d "$ZRAM_PATCH_DIR" ] && [ -d "$SCRIPT_DIR/../patches/sm8850/zram_patch" ]; then
    ZRAM_PATCH_DIR="$(realpath "$SCRIPT_DIR/../patches/sm8850/zram_patch")"
fi

SUKISU_NOVA_REPO="https://github.com/SukiSU-Nova/SukiSU-Nova.git"
SUKISU_NOVA_BRANCH="builtin-new"
TOOLCHAIN_BASE_URL="https://github.com/cctv18/oneplus_sm8650_toolchain/releases/download/LLVM-Clang19-r536225"

echo "================================================================="
echo "❄️  SNOWKERNEL — OPLUS SNAPDRAGON 8 ELITE GEN 5 (SM8850 · GKI 6.12.${KERNEL_SUBLEVEL})"
echo "   Target    : $DEVICE_NAME (ANYKERNEL_ONLY=$ANYKERNEL_ONLY)"
echo "   Kernel    : $KERNEL_REPO ($KERNEL_BRANCH)"
echo "   Release   : $STOCK_UNAME"
echo "   Toolchain : AOSP Clang 19 (r536225) + Rust v1.82.0"
echo "   Stealth   : SukiSU-Nova v3.0.0 | NoMount=$ENABLE_NOMOUNT | SuSFS=$ENABLE_SUSFS"
echo "   Perf/Net  : ADIOS=$ENABLE_ADIOS | BBRv3=$ENABLE_BBR3 | zRAM=$ENABLE_ZRAM_PATCH | BBG=1"
echo "   Workspace : $SOC_DIR"
echo "   Output    : $OUTPUT_DIR"
echo "================================================================="

# Pre-flight host tool checks
for tool in aarch64-linux-gnu-gcc python3 patch git curl unzip zip bc bison flex; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "❌ HOST TOOL MISSING: '$tool'. Run scripts/setup_linux_env.sh first."
        exit 1
    fi
done

if [ ! -e "$WORKSPACE/AnyKernel3/anykernel.sh" ]; then
    echo "❌ ASSET MISSING: $WORKSPACE/AnyKernel3/anykernel.sh"
    exit 1
fi
if [ "$ANYKERNEL_ONLY" != "1" ]; then
    for req in "$WORKSPACE/magiskboot" "$STOCK_BOOT"; do
        if [ ! -e "$req" ]; then
            echo "❌ ASSET MISSING: $req (or set ANYKERNEL_ONLY=1)"
            exit 1
        fi
    done
fi

mkdir -p "$SOC_DIR" "$OUTPUT_DIR"

download_file() {
    local url="$1" dst="$2"
    if command -v aria2c >/dev/null 2>&1; then
        aria2c -s16 -x16 -k1M --console-log-level=warn "$url" -d "$(dirname "$dst")" -o "$(basename "$dst")"
    else
        curl -fL --retry 3 "$url" -o "$dst"
    fi
}

# 0. Bootstrap AOSP Clang 19 (r536225), Rust v1.82.0, build-tools, kernel source & patches
echo "--> 0. Checking & bootstrapping SM8850 toolchain (Clang 19 + Rust 1.82) and repos..."
if [ ! -x "$CLANG19_DIR/bin/clang" ]; then
    echo "    Fetching AOSP LLVM/Clang 19 (r536225)..."
    mkdir -p "$CLANG19_DIR"
    download_file "$TOOLCHAIN_BASE_URL/clang-r536225.zip" "$SOC_DIR/clang19.zip"
    unzip -q "$SOC_DIR/clang19.zip" -d "$CLANG19_DIR"
    rm -f "$SOC_DIR/clang19.zip"
fi
echo "    [OK] Clang 19: $("$CLANG19_DIR/bin/clang" --version | head -n 1)"

if [ ! -x "$RUST_DIR/bin/rustc" ]; then
    echo "    Fetching AOSP Rust v1.82.0 toolchain for Linux 6.12..."
    mkdir -p "$RUST_DIR"
    download_file "$TOOLCHAIN_BASE_URL/rust.zip" "$SOC_DIR/rust.zip"
    unzip -q "$SOC_DIR/rust.zip" -d "$RUST_DIR"
    rm -f "$SOC_DIR/rust.zip"
fi
echo "    [OK] Rust: $("$RUST_DIR/bin/rustc" -V | head -n 1)"

if [ ! -d "$BUILD_TOOLS_DIR/linux-x86/bin" ] && [ ! -d "$SOC_DIR/prebuilts/kernel-build-tools/linux-x86/bin" ]; then
    echo "    Fetching AOSP kernel build-tools..."
    download_file "$TOOLCHAIN_BASE_URL/build-tools.zip" "$SOC_DIR/build-tools.zip"
    unzip -q -o "$SOC_DIR/build-tools.zip" -d "$SOC_DIR"
    rm -f "$SOC_DIR/build-tools.zip"
fi

if [ ! -d "$BP/.git" ]; then
    git clone --depth 5 https://github.com/Bouteillepleine/kernel_patches.git "$BP"
fi
echo "    [OK] bouteille_patches: $(git -C "$BP" rev-parse --short HEAD)"

if [ "$ENABLE_SUSFS" = "1" ]; then
    if [ ! -d "$SUSFS_DIR/.git" ]; then
        git clone --branch oki-android16-6.12 https://github.com/cctv18/susfs4oki.git "$SUSFS_DIR"
    fi
    if [ "$OFFLINE_PATCHES" != "1" ]; then
        git -C "$SUSFS_DIR" fetch origin oki-android16-6.12
        git -C "$SUSFS_DIR" reset --hard origin/oki-android16-6.12
    fi
    echo "    [OK] susfs4oki (oki-android16-6.12): $(git -C "$SUSFS_DIR" rev-parse --short HEAD)"
fi

if [ ! -d "$COMMON/.git" ]; then
    echo "    Cloning SM8850 kernel ($KERNEL_BRANCH)..."
    git clone --depth 1 --branch "$KERNEL_BRANCH" "$KERNEL_REPO" "$COMMON"
fi

# 1. Reset kernel tree to clean upstream state
echo "--> 1. Resetting SM8850 kernel tree ($KERNEL_BRANCH)..."
cd "$COMMON"
git reset --hard HEAD
git clean -fd
rm -rf KernelSU drivers/kernelsu Baseband-guard security/baseband-guard "$OUT" "$COMMON/out_stock_cfg" \
       "$COMMON/.nomount_seqno_state" "$COMMON/.nomount_setprocattr_state" "$COMMON/.nomount_statfs_state" \
       "$COMMON/arch/arm64/configs/stock_defconfig"

# 2. Remove ABI export protection & lock clean vermagic
echo "--> 2. Configuring vermagic -$CUSTOM_SUFFIX..."
rm -f android/abi_gki_protected_exports_* || true
: > "$COMMON/.scmversion"
for f in scripts/setlocalversion; do
    sed -i 's/ -dirty//g' "$f"
    sed -i '$i res=$(echo "$res" | sed '\''s/-dirty//g'\'')' "$f"
    sed -i "\$s|echo \"\\\$res\"|echo \"-${CUSTOM_SUFFIX}\"|" "$f"
done

# Configure Clang 19 + Rust 1.82.0 build environment (mandatory for android16-6.12)
export PATH="$CLANG19_DIR/bin:$RUST_DIR/bin:$BUILD_TOOLS_DIR/linux-x86/bin:$SOC_DIR/prebuilts/kernel-build-tools/linux-x86/bin:$PATH"
export RUSTC="rustc"
export BINDGEN="bindgen"
export LIBCLANG_PATH="$CLANG19_DIR/lib"
export KCFLAGS="-no-canonical-prefixes -O2 -pipe -Wno-error -fno-stack-protector -D__ANDROID_COMMON_KERNEL__"
export KBUILD_BUILD_USER="build-user"
export KBUILD_BUILD_HOST="build-host"
export KBUILD_BUILD_VERSION="1"
export KBUILD_BUILD_TIMESTAMP="$STOCK_TIMESTAMP"

MAKE_BASE_ARGS=(
    LLVM=1
    ARCH=arm64
    CROSS_COMPILE=aarch64-linux-gnu-
    LD=ld.lld
    HOSTLD=ld.lld
    AR=llvm-ar
    NM=llvm-nm
    OBJCOPY=llvm-objcopy
    READELF=llvm-readelf
    RUSTC=rustc
    BINDGEN=bindgen
)
if command -v ccache >/dev/null 2>&1; then
    export CCACHE_DIR="${CCACHE_DIR:-$HOME/.cache/ccache_sm8850}"
    export CCACHE_SLOPPINESS="file_macro,time_macros"
    MAKE_BASE_ARGS+=(CC="ccache clang" HOSTCC="ccache clang")
else
    MAKE_BASE_ARGS+=(CC="clang" HOSTCC="clang")
fi

# 3. Capture clean stock_defconfig for /proc/config.gz spoof
echo "--> 3. Capturing clean stock_defconfig for /proc/config.gz spoof..."
make -j"$(nproc)" "${MAKE_BASE_ARGS[@]}" O=out_stock_cfg gki_defconfig >/dev/null
scripts/config --file out_stock_cfg/.config \
    --set-str LOCALVERSION "-${CUSTOM_SUFFIX}" \
    -d LOCALVERSION_AUTO
make -j"$(nproc)" "${MAKE_BASE_ARGS[@]}" O=out_stock_cfg olddefconfig >/dev/null
install -m 0644 out_stock_cfg/.config "$COMMON/arch/arm64/configs/stock_defconfig"
rm -rf out_stock_cfg

python3 - <<'PY'
import time
from pathlib import Path

mk = Path("kernel/Makefile")
src = mk.read_text(encoding="utf-8")
old_rule = "$(obj)/config_data: $(KCONFIG_CONFIG) FORCE"
new_rule = "$(obj)/config_data: $(srctree)/arch/arm64/configs/stock_defconfig FORCE"
if old_rule in src:
    src = src.replace(old_rule, new_rule, 1)
    if "__STOCK_CONFIG_STAMP__" not in src:
        src += f"\nCFLAGS_configs.o += -D__STOCK_CONFIG_STAMP__={int(time.time())}\n"
    mk.write_text(src, encoding="utf-8")
    print("    [OK] Repointed /proc/config.gz to clean SM8850 stock_defconfig")
PY

# 4. Backport Linux 6.12 CVEs (fuzz 0) + ktime_get_warn_once + unicode_bypass_fix
echo "--> 4. Applying Linux 6.12 security CVE backports (fuzz 0)..."
CVE_DIR="$BP/common/cve/6.12"
SUB=$(awk '/^SUBLEVEL *=/{print $3; exit}' Makefile)
cve_applied=0; cve_present=0; cve_na=0
for n in $(ls "$CVE_DIR" | grep -oE '^[0-9]{4}-CVE-[0-9]+-[0-9]+' | sort -u); do
    r=""
    for v in "$CVE_DIR/$n.patch" "$CVE_DIR/$n".v*.patch; do
        [ -f "$v" ] || continue
        if patch -p1 -R --dry-run -s -f -F0 < "$v" >/dev/null 2>&1; then
            r="already present"; cve_present=$((cve_present+1)); break
        fi
        if patch -p1 --dry-run -s -f -F0 < "$v" >/dev/null 2>&1; then
            patch -p1 -s -f -F0 --no-backup-if-mismatch < "$v"
            r="applied $(basename "$v")"; cve_applied=$((cve_applied+1)); break
        fi
    done
    if [ -z "$r" ] && [ -f "$CVE_DIR/markers" ]; then
        while IFS='|' read -r p f kind re; do
            [ "$p" = "$n" ] || continue
            if [ "$kind" = fixed ] && [ -f "$f" ] && grep -qP -- "$re" "$f"; then
                r="already present (marker)"; cve_present=$((cve_present+1)); break
            fi
            if [ "$kind" = requires ] && ( [ ! -f "$f" ] || ! grep -qP -- "$re" "$f" ); then
                r="not applicable"; cve_na=$((cve_na+1)); break
            fi
            if [ "$kind" = minsub ] && [ "$SUB" -lt "$re" ]; then
                r="not applicable (< .$re)"; cve_na=$((cve_na+1)); break
            fi
        done < "$CVE_DIR/markers"
    fi
    if [ -z "$r" ]; then
        echo "    [WARN] CVE $n skipped (tree divergence on 6.12.${SUB})"
    else
        echo "    [CVE] $n: $r"
    fi
done
echo "    [OK] CVE 6.12 Summary: ${cve_applied} applied, ${cve_present} already present, ${cve_na} n/a"

if [ -f "$BP/common/ktime_get_warn_once.patch" ] && ! grep -q "WARN_ON_ONCE(timekeeping_suspended)" kernel/time/timekeeping.c; then
    patch -p1 -F0 --forward --no-backup-if-mismatch < "$BP/common/ktime_get_warn_once.patch" || true
fi
if [ -f "$BP/common/unicode_bypass_fix_6.1+.patch" ]; then
    if ! patch -p1 -R --dry-run -s -f -F0 < "$BP/common/unicode_bypass_fix_6.1+.patch" >/dev/null 2>&1; then
        patch -p1 -F0 --forward --no-backup-if-mismatch < "$BP/common/unicode_bypass_fix_6.1+.patch" || true
    fi
fi

# 5. Install SukiSU-Nova (builtin-new)
echo "--> 5. Installing SukiSU-Nova ($SUKISU_NOVA_BRANCH)..."
git clone --depth 1 --branch "$SUKISU_NOVA_BRANCH" "$SUKISU_NOVA_REPO" "$COMMON/KernelSU"
(cd "$COMMON/KernelSU" && echo "    [OK] SukiSU-Nova: $(git rev-parse --short HEAD) ($(git log -1 --pretty=%s))")

cd "$COMMON/drivers"
ln -sf "$(realpath --relative-to="$COMMON/drivers" "$COMMON/KernelSU/kernel")" "kernelsu"
grep -q "kernelsu" "$COMMON/drivers/Makefile" || printf '\nobj-$(CONFIG_KSU) += kernelsu/\n' >> "$COMMON/drivers/Makefile"
grep -q 'source "drivers/kernelsu/Kconfig"' "$COMMON/drivers/Kconfig" || sed -i '/endmenu/i source "drivers/kernelsu/Kconfig"' "$COMMON/drivers/Kconfig"
cd "$COMMON"

# 6. Apply NoMount Prism + SuSFS v2.4.0 (android16-6.12)
export COMMON_KERNEL_FOLDER="$COMMON"
export BOUTEILLE_KERNEL_PATCHES_FOLDER="$BP"
export KSU_FOLDER="$COMMON/KernelSU"
export GITHUB_WORKSPACE="$SOC_DIR/nm_work"
export GITHUB_ENV="$SOC_DIR/nm_work/github_env"
export KERNEL_VER="6.12"
export ANDROID_VER="android16"
export SUSFS_FOLDER="$SUSFS_DIR"
export SUSFS_KERNEL_BRANCH="gki-android16-6.12"
mkdir -p "$GITHUB_WORKSPACE"
: > "$GITHUB_ENV"

if [ "$ENABLE_NOMOUNT" = "1" ]; then
    echo "--> 6a. Applying NoMount Prism stack (hookless + _hook + _pathhide + _ghost) for 6.12..."
    bash "$BP/scripts/apply_nomount_stack.sh" all
fi

if [ "$ENABLE_SUSFS" = "1" ]; then
    echo "--> 6b. Applying SuSFS v2.4.0 (oki-android16-6.12)..."
    cp "$SUSFS_DIR/kernel_patches/fs/"* "$COMMON/fs/"
    cp "$SUSFS_DIR/kernel_patches/include/linux/"* "$COMMON/include/linux/"

    python3 - <<'PY'
from pathlib import Path
p = Path("fs/susfs.c")
src = p.read_text(encoding="utf-8")
old = "#else\n#define SUSFS_LOGI(fmt, ...) \n#define SUSFS_LOGE(fmt, ...) \n#endif"
new = "#else\n#define SUSFS_LOGI(fmt, ...)\n#define SUSFS_LOGE(fmt, ...)\n#define SUSFS_LOGI_RL(fmt, ...)\n#define SUSFS_LOGE_RL(fmt, ...)\n#endif"
if old in src:
    p.write_text(src.replace(old, new, 1), encoding="utf-8")
PY

    if [ "$ENABLE_NOMOUNT" = "1" ]; then
        SUSFS_STAGE="$SOC_DIR/nm_work/susfs_stage"
        rm -rf "$SUSFS_STAGE"
        mkdir -p "$SUSFS_STAGE/kernel_patches/fs" "$SUSFS_STAGE/kernel_patches/include/linux"
        cp "$COMMON/fs/susfs.c" "$SUSFS_STAGE/kernel_patches/fs/"
        cp "$COMMON/include/linux/susfs.h" "$COMMON/include/linux/susfs_def.h" "$SUSFS_STAGE/kernel_patches/include/linux/"
        cp "$SUSFS_DIR/kernel_patches/50_add_susfs_in_gki-android16-6.12.patch" "$SUSFS_STAGE/kernel_patches/"
        SUSFS_FOLDER="$SUSFS_STAGE" bash "$BP/scripts/apply_susfs_kernel.sh" prepare
        SUSFS_FOLDER="$SUSFS_STAGE" bash "$BP/scripts/apply_susfs_kernel.sh" apply
        python3 -I "$BP/scripts/fix_susfs_nd_flags.py" "$COMMON"
        python3 -I "$BP/scripts/assert_guard_sites.py" "$COMMON"
        bash "$BP/scripts/apply_nomount_stack.sh" seqno
        bash "$BP/scripts/apply_nomount_stack.sh" postsusfs
        bash "$BP/scripts/apply_nomount_stack.sh" verify hookless hook pathhide ghost
    else
        patch -p1 -F3 --forward --no-backup-if-mismatch < "$SUSFS_DIR/kernel_patches/50_add_susfs_in_gki-android16-6.12.patch"
    fi
fi

# 7. zRAM LZ4 v1.10.0 + ZSTD 1.5.7 (6.12)
if [ "$ENABLE_ZRAM_PATCH" = "1" ] && [ -d "$ZRAM_PATCH_DIR" ]; then
    echo "--> 7. Applying zRAM LZ4 v1.10.0 + ZSTD 1.5.7 (SM8850 6.12)..."
    if [ -f "$ZRAM_PATCH_DIR/001-lz4.patch" ]; then
        patch --no-backup-if-mismatch -p1 -F3 < "$ZRAM_PATCH_DIR/001-lz4.patch"
    fi
    sed -i 's/#define LZ4LIB_VISIBILITY __attribute__((visibility("default")))/#define LZ4LIB_VISIBILITY/' "$COMMON/lib/lz4/lz4.h" "$COMMON/lib/lz4/lz4hc.h" 2>/dev/null || true
    if [ -f "$ZRAM_PATCH_DIR/002-zstd.patch" ]; then
        patch --no-backup-if-mismatch -p1 -F3 < "$ZRAM_PATCH_DIR/002-zstd.patch"
    fi
fi

# 8. Baseband Guard (BBG)
echo "--> 8. Installing Baseband Guard (BBG)..."
curl -sSL https://github.com/cctv18/Baseband-guard/raw/master/setup.sh | bash
sed -i '/^config LSM$/,/^help$/{ /^[[:space:]]*default/ { /baseband_guard/! s/selinux/selinux,baseband_guard/ } }' security/Kconfig

# 9. BBRv3 (android16-6.12 + 0003-6.12 per-socket ctx)
if [ "$ENABLE_BBR3" = "1" ]; then
    echo "--> 9. Applying BBRv3 (android16-6.12 + 0003-6.12 KMI-safe ctx)..."
    patch -p1 -F3 --forward --no-backup-if-mismatch < "$BP/common/bbrv3/0001-net-tcp-backport-BBRv3-to-android16-6.12.patch"
    patch -p1 -F0 --forward --no-backup-if-mismatch < "$BP/common/bbrv3/0003-net-tcp-bbr3-own-the-private-ctx-per-socket-6.12.patch"
fi

# 10. ADIOS I/O Scheduler (6.12)
if [ "$ENABLE_ADIOS" = "1" ]; then
    echo "--> 10. Applying ADIOS I/O Scheduler (6.12)..."
    patch -p1 --ignore-whitespace -F3 --forward --no-backup-if-mismatch < "$BP/experimental/adios_ioscheduler_6.12.patch"
fi

# 11. Configure gki_defconfig (including Rust for android16-6.12)
echo "--> 11. Configuring SM8850 gki_defconfig (Rust + Pro Stack)..."
cat >> "$DEFCONFIG_FILE" <<'EOF'
CONFIG_RUST=y
CONFIG_ANDROID_BINDER_IPC_RUST=m
CONFIG_KSU=y
CONFIG_KSU_LSM_SECURITY_HOOKS=y
CONFIG_KSU_FEATURE_ADBROOT=y
CONFIG_TMPFS_XATTR=y
CONFIG_TMPFS_POSIX_ACL=y
CONFIG_CC_OPTIMIZE_FOR_PERFORMANCE=y
CONFIG_NET_SCH_FQ=y
CONFIG_NET_SCH_FQ_CODEL=y
CONFIG_NET_SCH_CAKE=y
CONFIG_IP_NF_TARGET_TTL=y
CONFIG_IP6_NF_TARGET_HL=y
CONFIG_IP6_NF_MATCH_HL=y
CONFIG_NETFILTER_XT_MATCH_ADDRTYPE=y
CONFIG_NETFILTER_XT_SET=y
CONFIG_IP_SET=y
CONFIG_IP_SET_MAX=65534
CONFIG_IP6_NF_NAT=y
CONFIG_IP6_NF_TARGET_MASQUERADE=y
CONFIG_BBG=y
EOF

[ "$ENABLE_NOMOUNT" = "1" ] && echo "CONFIG_NOMOUNT=y" >> "$DEFCONFIG_FILE"
if [ "$ENABLE_SUSFS" = "1" ]; then
    cat >> "$DEFCONFIG_FILE" <<'EOF'
CONFIG_KSU_SUSFS=y
CONFIG_KSU_SUSFS_INLINE_HOOK=y
CONFIG_KSU_SUSFS_SUS_PATH=y
CONFIG_KSU_SUSFS_SUS_MOUNT=y
CONFIG_KSU_SUSFS_SUS_KSTAT=y
CONFIG_KSU_SUSFS_SPOOF_UNAME=y
CONFIG_KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS=y
CONFIG_KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG=y
CONFIG_KSU_SUSFS_OPEN_REDIRECT=y
CONFIG_KSU_SUSFS_SUS_MAP=y
CONFIG_KSU_SUSFS_ENABLE_LOG=n
CONFIG_KSU_SUSFS_PRIORITY_UID_FILTER=n
EOF
fi
if [ "$ENABLE_BBR3" = "1" ]; then
    cat >> "$DEFCONFIG_FILE" <<'EOF'
CONFIG_TCP_CONG_ADVANCED=y
CONFIG_TCP_CONG_BBR=y
CONFIG_TCP_CONG_BBR3=y
CONFIG_DEFAULT_BBR3=y
CONFIG_DEFAULT_TCP_CONG="bbr3"
EOF
fi
if [ "$ENABLE_ADIOS" = "1" ]; then
    cat >> "$DEFCONFIG_FILE" <<'EOF'
CONFIG_MQ_IOSCHED_ADIOS=y
CONFIG_MQ_IOSCHED_DEFAULT_ADIOS=y
EOF
fi

sed -i "s/check_defconfig//" ./build.config.gki 2>/dev/null || true

make -j"$(nproc)" "${MAKE_BASE_ARGS[@]}" O=out gki_defconfig
scripts/config --file "$OUT/.config" \
    --set-str LOCALVERSION "-${CUSTOM_SUFFIX}" \
    -d LOCALVERSION_AUTO \
    -d KSU_DEBUG \
    -d KSU_SUSFS_ENABLE_LOG \
    -d KSU_SUSFS_PRIORITY_UID_FILTER \
    -d KPM \
    -d REKERNEL

LSM_CURRENT=$(grep '^CONFIG_LSM=' "$OUT/.config" | cut -d'"' -f2 || true)
if [ -n "$LSM_CURRENT" ] && ! echo "$LSM_CURRENT" | grep -q 'baseband_guard'; then
    scripts/config --file "$OUT/.config" --set-str CONFIG_LSM "${LSM_CURRENT},baseband_guard"
fi
make -j"$(nproc)" "${MAKE_BASE_ARGS[@]}" O=out olddefconfig

if [ "$ENABLE_NOMOUNT" = "1" ]; then
    bash "$BP/scripts/apply_nomount_stack.sh" assert-config
fi

# 12. Compile Kernel Image
echo "--> 12. Compiling SM8850 GKI 6.12.${KERNEL_SUBLEVEL} Image (Clang 19 + Rust 1.82, Threads: $(nproc))..."
make -j"$(nproc)" "${MAKE_BASE_ARGS[@]}" O=out Image

OUT_IMAGE="$OUT/arch/arm64/boot/Image"
test -f "$OUT_IMAGE"

# 13. Post-build Verification Gates
echo "--> 13. Running SM8850 Post-Build Verification Gates..."
if [ -f "$COMMON/android/abi_gki_aarch64.stg" ] && [ -f "$OUT/vmlinux.symvers" ]; then
    python3 - "$COMMON/android/abi_gki_aarch64.stg" "$OUT/vmlinux.symvers" <<'PY'
import re, sys
stg_block = re.compile(r"^elf_symbol \{\n(.*?)^\}", re.M | re.S)
stg_field = re.compile(r"^\s+(\w+): (.+)$", re.M)
abi = {}
for m in stg_block.finditer(open(sys.argv[1], encoding="utf-8", errors="replace").read()):
    f = dict(stg_field.findall(m.group(1)))
    name = f.get("name", "").strip().strip('"')
    crc = f.get("crc", "").strip()
    if f.get("is_defined", "").strip() == "true" and name and crc.startswith("0x"):
        abi[name] = int(crc, 16)
built = {}
for line in open(sys.argv[2], encoding="utf-8", errors="replace"):
    parts = line.split("\t")
    if len(parts) >= 2 and parts[0].startswith("0x"):
        built[parts[1]] = int(parts[0], 16)
checked = sum(1 for n in abi if n in built)
changed = sorted((n, abi[n], built[n]) for n in abi if n in built and built[n] != abi[n])
print(f"    [Gate 1 - KMI] Checked {checked}/{len(abi)} ABI symbols · {len(changed)} CRC changed")
if changed:
    for n, a, b in changed[:20]:
        print(f"      ❌ CRC CHANGED: {n}: stock=0x{a:08x} != built=0x{b:08x}")
    sys.exit(3)
PY
fi

IMAGE_BYTES=$(stat -c "%s" "$OUT_IMAGE")
echo "    [Gate 2 - Size] Image size = ${IMAGE_BYTES} bytes"
grep -a -q "Linux version ${STOCK_UNAME} " "$OUT_IMAGE"
echo "    [Gate 3 - Vermagic] Matched ${STOCK_UNAME}"

IKCFG_FILE=$(mktemp)
trap 'rm -f "$IKCFG_FILE"' EXIT
sh "$COMMON/scripts/extract-ikconfig" "$OUT_IMAGE" > "$IKCFG_FILE"
if grep -qE 'CONFIG_KSU|CONFIG_NOMOUNT|SUSFS|MQ_IOSCHED_ADIOS|TCP_CONG_BBR3' "$IKCFG_FILE"; then
    echo "❌ Gate 4 FAILED: /proc/config.gz contains custom/root markers!"
    exit 1
fi
rm -f "$IKCFG_FILE"
echo "    [Gate 4 - IKCONFIG] /proc/config.gz is clean stock!"

# 14. Package AnyKernel3 (+ optional boot.img repack)
AK3_OUT="$OUTPUT_DIR/Anykernel3-SnowKernel-${DEVICE_NAME}-SukiSU-Nova-v3.0.0-Pro-Clang19.zip"
BOOT_OUT="$OUTPUT_DIR/boot_SnowKernel_${DEVICE_NAME}_SukiSU_Nova_v3.0.0_Pro_Clang19.img"

if [ "$ANYKERNEL_ONLY" != "1" ]; then
    REPACK_DIR="$SOC_DIR/repack_sm8850"
    rm -rf "$REPACK_DIR"
    mkdir -p "$REPACK_DIR"
    cd "$REPACK_DIR"
    cp "$WORKSPACE/magiskboot" ./magiskboot && chmod +x ./magiskboot
    cp "$STOCK_BOOT" ./boot.img
    ./magiskboot unpack boot.img
    cp "$OUT_IMAGE" ./kernel
    ./magiskboot repack boot.img new-boot.img
    cp new-boot.img "$BOOT_OUT"
    rm -rf "$REPACK_DIR"
fi

cd "$WORKSPACE/AnyKernel3"
cp "$OUT_IMAGE" ./Image
rm -f "$AK3_OUT"
zip -r9 "$AK3_OUT" * -x .git .gitignore README.md
rm -f ./Image

echo "================================================================="
echo "🎉 SNOWKERNEL SM8850 (6.12.${KERNEL_SUBLEVEL}) BUILD COMPLETE:"
echo "   AnyKernel3 Zip: $AK3_OUT"
[ "$ANYKERNEL_ONLY" != "1" ] && echo "   Fastboot Image: $BOOT_OUT"
echo "================================================================="
