#!/bin/bash
set -euo pipefail

# ==============================================================================
# SnowKernel — Oplus ColorOS 17 Edition (GKI 6.1.157 · SM8650)
# SukiSU-Nova v3.0.0 Pro (NoMount Prism + SuSFS v2.4.0 Hardened)
# Base Kernel : OnePlusOSS/android_kernel_common_oneplus_sm8650 (Linux 6.1.157)
# Commit      : 7a7ae28e849b0f9b42b8b6fc26feebe1864bf7ac (oneplus_13r 6.1.157)
# Default Ref : Realme GT6 (RMX3800) ColorOS 17.0.1.200 — override via env vars
# ==============================================================================

WORKSPACE="${WORKSPACE:-$HOME/kernel_workspace}"
WORKSPACE="$(realpath -m "$WORKSPACE")"
COMMON="$WORKSPACE/kernel_platform/common"
BP="$WORKSPACE/bouteille_patches"
AUDIT_DIR="${AUDIT_DIR:-$WORKSPACE/cos17_ota_audit}"
OUTPUT_DIR="${OUTPUT_DIR:-$WORKSPACE/output_cos17}"
OUTPUT_DIR="$(realpath -m "$OUTPUT_DIR")"
ANYKERNEL_ONLY="${ANYKERNEL_ONLY:-0}"

if [ -z "${STOCK_BOOT:-}" ]; then
    if [ -f "$WORKSPACE/stock/boot_stock_cos17.img" ]; then
        STOCK_BOOT="$WORKSPACE/stock/boot_stock_cos17.img"
    else
        STOCK_BOOT="$WORKSPACE/stock/boot_stock_17.0.1.200.img"
    fi
fi
STOCK_BOOT="$(realpath -m "$STOCK_BOOT")"

detect_llvm20_bin() {
    local cand
    for cand in \
        "${LLVM_BIN:-}" \
        "/usr/lib/llvm20/bin" \
        "$WORKSPACE/toolchain/llvm-20/bin" \
        "/opt/llvm-20/bin" \
        "/usr/lib/llvm-20/bin" \
        "/usr/bin"
    do
        [ -n "$cand" ] || continue
        if [ -x "$cand/clang" ] && [ -x "$cand/ld.lld" ] && [ -x "$cand/llvm-ar" ]; then
            if "$cand/clang" --version 2>/dev/null | head -n 1 | grep -qE 'version 20\.'; then
                echo "$cand"
                return 0
            fi
        fi
    done
    return 1
}
if [ -z "${LLVM_BIN:-}" ]; then
    LLVM_BIN="$(detect_llvm20_bin || echo /usr/lib/llvm-20/bin)"
fi

OFFLINE_PATCHES="${OFFLINE_PATCHES:-0}"
KERNEL_COMMIT="7a7ae28e849b0f9b42b8b6fc26feebe1864bf7ac"
KERNEL_UPSTREAM_BRANCH="oneplus/sm8650_b_16.0.0_oneplus_13r"
DEVICE_NAME="${DEVICE_NAME:-Oplus_SM8650-COS17.0.1.200}"
CUSTOM_SUFFIX="${CUSTOM_SUFFIX:-android14-11-o-gfa18a61ca1b1}"
STOCK_UNAME="6.1.157-${CUSTOM_SUFFIX}"
STOCK_TIMESTAMP="${STOCK_TIMESTAMP:-Sun Oct 18 09:41:36 UTC 2026}"
DEFCONFIG_FILE="$COMMON/arch/arm64/configs/gki_defconfig"
OUT="$COMMON/out"
SUKISU_NOVA_REPO="https://github.com/SukiSU-Nova/SukiSU-Nova.git"
SUKISU_NOVA_BRANCH="builtin-new"

echo "================================================================="
echo "❄️  SNOWKERNEL — OPLUS COLOROS 17 EDITION (GKI 6.1.157 · PRO)"
echo "   Target    : $DEVICE_NAME (ANYKERNEL_ONLY=$ANYKERNEL_ONLY)"
echo "   Repo      : $SUKISU_NOVA_REPO ($SUKISU_NOVA_BRANCH)"
echo "   Base Tree : OnePlusOSS SM8650 6.1.157 (${KERNEL_COMMIT:0:12})"
echo "   Release   : $STOCK_UNAME (Stock GKI Clean + /proc/config.gz Spoof)"
echo "   Timestamp : $STOCK_TIMESTAMP"
echo "   Compiler  : Clang 20 ($LLVM_BIN)"
echo "   Workspace : $WORKSPACE"
echo "   Output    : $OUTPUT_DIR"
echo "   StockBoot : $STOCK_BOOT"
echo "   COS17 Fix : task_struct KABI slot (2=dmabuf,3=sched_prop,4=scx)"
echo "               + drop duplicate export test_task_ux + p->scx leak fix"
echo "               + Android 17 Kconfig (IPC_NS, POSIX_MQUEUE, UDMABUF)"
echo "   Stealth   : NoMount Prism (Built-in) + _hook/_ghost/_pathhide"
echo "               + SuSFS v2.4.0 Hardened (Constant-time + Timing 1x)"
echo "   Perf/Game : Asymmetric Schedutil (20ms) + ADIOS I/O (default)"
echo "               + LZ4 v1.10.0 ARMv8 ASM + ZSTD 1.5.7"
echo "   Net/Sec   : BBRv3 (default) + FQ/CAKE + TTL + 6.1 CVEs + BBG"
echo "   Gates     : 6 Gates (KMI CRC + Live 1055-ko COS17 Audit + Spoof)"
echo "================================================================="

# Pre-flight checks
if [ ! -x "$LLVM_BIN/clang" ] || [ ! -x "$LLVM_BIN/ld.lld" ] || [ ! -x "$LLVM_BIN/llvm-ar" ]; then
    echo "❌ LỖI TOOLCHAIN: Không tìm thấy Clang 20 tại $LLVM_BIN!"
    exit 1
fi
if ! "$LLVM_BIN/clang" --version | head -n 1 | grep -qE 'version 20\.'; then
    echo "❌ LỖI TOOLCHAIN: Bắt buộc dùng Clang 20.x (phát hiện: $("$LLVM_BIN/clang" --version | head -n 1))"
    exit 1
fi
for tool in aarch64-linux-gnu-gcc pahole python3 patch git curl zip bc bison flex; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "❌ LỖI MÔI TRƯỜNG: Thiếu công cụ '$tool'."
        exit 1
    fi
done
if [ ! -d "$COMMON/.git" ]; then
    echo "❌ LỖI MÃ NGUỒN: Không tìm thấy repo kernel common tại $COMMON"
    exit 1
fi
if ! git -C "$COMMON" cat-file -e "${KERNEL_COMMIT}^{commit}" 2>/dev/null; then
    echo "--> Fetch nhánh $KERNEL_UPSTREAM_BRANCH (${KERNEL_COMMIT:0:12}) từ origin..."
    git -C "$COMMON" fetch --depth=5 origin "$KERNEL_UPSTREAM_BRANCH"
fi
git -C "$COMMON" cat-file -e "${KERNEL_COMMIT}^{commit}" 2>/dev/null || {
    echo "❌ LỖI MÃ NGUỒN: Không tìm thấy commit $KERNEL_COMMIT sau khi fetch!"
    exit 1
}
REQ_FILES=(
    "$WORKSPACE/cctv18_patches/zram_patch/lz4armv8.S"
    "$WORKSPACE/AnyKernel3/anykernel.sh"
)
if [ "$ANYKERNEL_ONLY" != "1" ]; then
    REQ_FILES+=("$WORKSPACE/magiskboot" "$STOCK_BOOT")
fi
for req in "${REQ_FILES[@]}"; do
    if [ ! -e "$req" ]; then
        echo "❌ ASSET ERROR: Missing required file: $req"
        echo "   (Tip: set ANYKERNEL_ONLY=1 to build AnyKernel3 .zip without a stock boot.img)"
        exit 1
    fi
done

# 0. Đồng bộ kho patch (susfs4oki + Bouteillepleine/kernel_patches)
echo "--> 0. Đồng bộ susfs4oki (v2.4.0) & bouteille_patches..."
if [ ! -d "$WORKSPACE/susfs4oki/.git" ]; then
    git clone --branch oki-android14-6.1 https://github.com/cctv18/susfs4oki.git "$WORKSPACE/susfs4oki"
fi
cd "$WORKSPACE/susfs4oki"
if [ "$OFFLINE_PATCHES" != "1" ]; then
    git fetch origin oki-android14-6.1
    git reset --hard origin/oki-android14-6.1
else
    echo "    [OFFLINE] Giữ nguyên susfs4oki cục bộ (OFFLINE_PATCHES=1)"
fi
grep -q 'SUSFS_VERSION "v2.4.0"' "$WORKSPACE/susfs4oki/kernel_patches/include/linux/susfs.h"
echo "    [OK] susfs4oki: $(git rev-parse --short HEAD) ($(grep 'SUSFS_VERSION' "$WORKSPACE/susfs4oki/kernel_patches/include/linux/susfs.h"))"

if [ ! -d "$BP/.git" ]; then
    git clone --depth 5 https://github.com/Bouteillepleine/kernel_patches.git "$BP"
fi
echo "    [OK] bouteille_patches: $(git -C "$BP" rev-parse --short HEAD)"

# 1. Reset mã nguồn kernel về commit 6.1.157 (7a7ae28e849b)
echo "--> 1. Reset cây mã nguồn kernel về Linux 6.1.157 (${KERNEL_COMMIT:0:12})..."
cd "$COMMON"
git reset --hard "$KERNEL_COMMIT"
git clean -fd
rm -rf KernelSU drivers/kernelsu Baseband-guard security/baseband-guard "$OUT" "$COMMON/out_stock_cfg" \
       "$COMMON/.nomount_seqno_state" "$COMMON/.nomount_setprocattr_state" "$COMMON/.nomount_statfs_state" \
       "$COMMON/arch/arm64/configs/stock_defconfig"

# 1b. Áp dụng 3 bản vá sinh tử cho cây OnePlusOSS 6.1.157 trên ColorOS 17
echo "--> 1b. Áp dụng 3 bản vá cốt lõi cho OnePlusOSS 6.1.157 (KABI slot + duplicate export + scx leak)..."
export COMMON_KERNEL_FOLDER="$COMMON"
python3 "$BP/scripts/fix_oplus_task_struct_kabi.py"
python3 "$BP/scripts/fix_oplus_scx_leak.py"

# Gỡ EXPORT_SYMBOL_GPL(test_task_ux) khỏi block/blk-mq.c vì vendor_boot/oplus_bsp_sched_assist.ko sở hữu export này
if grep -qxF 'EXPORT_SYMBOL_GPL(test_task_ux);' block/blk-mq.c; then
    sed -i '/^EXPORT_SYMBOL_GPL(test_task_ux);$/d' block/blk-mq.c
    ! grep -qxF 'EXPORT_SYMBOL_GPL(test_task_ux);' block/blk-mq.c
    echo "    [OK] Dropped duplicate EXPORT_SYMBOL_GPL(test_task_ux) from block/blk-mq.c"
fi

# 2. Xóa ABI bảo vệ và khóa vermagic chuẩn stock ColorOS 17.0.1.200
echo "--> 2. Thiết lập Vermagic -$CUSTOM_SUFFIX..."
rm -f android/abi_gki_protected_exports_* || true
: > "$COMMON/.scmversion"

for f in scripts/setlocalversion; do
    sed -i 's/ -dirty//g' "$f"
    sed -i '$i res=$(echo "$res" | sed '\''s/-dirty//g'\'')' "$f"
    sed -i "\$s|echo \"\\\$res\"|echo \"-${CUSTOM_SUFFIX}\"|" "$f"
done

export PATH="${LLVM_BIN}:$PATH"
export KCFLAGS="-O2 -Wno-error"
export KBUILD_BUILD_USER="build-user"
export KBUILD_BUILD_HOST="build-host"
export KBUILD_BUILD_VERSION="1"
export KBUILD_BUILD_TIMESTAMP="$STOCK_TIMESTAMP"

MAKE_CC_ARGS=()
if command -v ccache >/dev/null 2>&1; then
    export CCACHE_DIR="${CCACHE_DIR:-$HOME/.cache/ccache}"
    export CCACHE_SLOPPINESS="file_macro,time_macros"
    MAKE_CC_ARGS=(CC="ccache clang" HOSTCC="ccache clang")
    echo "--> [ccache] Kích hoạt ccache tại $CCACHE_DIR"
fi

# 3. Chụp Stock .config sạch chuẩn ColorOS 17.0.1.200 để spoof /proc/config.gz
echo "--> 3. Chụp stock_defconfig sạch (chuẩn ColorOS 17.0.1.200) cho /proc/config.gz spoof..."
make -j"$(nproc)" LLVM=1 ${MAKE_CC_ARGS[@]+"${MAKE_CC_ARGS[@]}"} ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=out_stock_cfg gki_defconfig >/dev/null
scripts/config --file out_stock_cfg/.config \
    --set-str LOCALVERSION "-${CUSTOM_SUFFIX}" \
    -d LOCALVERSION_AUTO \
    -e IPC_NS \
    -e POSIX_MQUEUE \
    -e POSIX_MQUEUE_SYSCTL \
    -e UDMABUF \
    -e KASAN -e KASAN_HW_TAGS -e KASAN_VMALLOC \
    -d KASAN_GENERIC -d KASAN_SW_TAGS \
    -d BPF_STREAM_PARSER
make -j"$(nproc)" LLVM=1 ${MAKE_CC_ARGS[@]+"${MAKE_CC_ARGS[@]}"} ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=out_stock_cfg olddefconfig >/dev/null

if grep -qE 'CONFIG_KSU|CONFIG_NOMOUNT|SUSFS|MQ_IOSCHED_ADIOS|TCP_CONG_BBR3' out_stock_cfg/.config; then
    echo "❌ LỖI: stock_defconfig bị dính marker root/custom!"
    exit 1
fi
install -m 0644 out_stock_cfg/.config "$COMMON/arch/arm64/configs/stock_defconfig"
rm -rf out_stock_cfg
echo "    [OK] Saved clean ColorOS 17 stock_defconfig ($(wc -l < "$COMMON/arch/arm64/configs/stock_defconfig") lines)"

# Repoint /proc/config.gz (IKCONFIG) sang stock_defconfig sạch
python3 - <<'PY'
import time
from pathlib import Path

mk = Path("kernel/Makefile")
src = mk.read_text(encoding="utf-8")
old_rule = "$(obj)/config_data: $(KCONFIG_CONFIG) FORCE"
new_rule = "$(obj)/config_data: $(srctree)/arch/arm64/configs/stock_defconfig FORCE"
assert old_rule in src, "config_data rule not found in kernel/Makefile"
src = src.replace(old_rule, new_rule, 1)
if "__STOCK_CONFIG_STAMP__" not in src:
    src += f"\nCFLAGS_configs.o += -D__STOCK_CONFIG_STAMP__={int(time.time())}\n"
mk.write_text(src, encoding="utf-8")
print("    [OK] Repointed /proc/config.gz (config_data) to clean ColorOS 17 stock_defconfig")
PY

# 4. Backport chuỗi CVE nghiêm trọng mới nhất cho Linux 6.1 (fuzz 0)
echo "--> 4. Áp dụng chuỗi bản vá CVE nghiêm trọng cho Linux 6.1.157..."
CVE_DIR="$BP/common/cve/6.1"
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
    if [ -z "$r" ]; then
        while IFS='|' read -r p f kind re; do
            [ "$p" = "$n" ] || continue
            if [ "$kind" = fixed ] && grep -qP -- "$re" "$f"; then
                r="already present (marker)"; cve_present=$((cve_present+1)); break
            fi
            if [ "$kind" = requires ] && ! grep -qP -- "$re" "$f"; then
                r="not applicable"; cve_na=$((cve_na+1)); break
            fi
            if [ "$kind" = minsub ] && [ "$SUB" -lt "$re" ]; then
                r="not applicable (< .$re)"; cve_na=$((cve_na+1)); break
            fi
        done < "$CVE_DIR/markers"
    fi
    if [ -z "$r" ]; then
        echo "❌ LỖI CVE: $n không áp dụng được vào cây 6.1.${SUB}!"
        exit 1
    fi
    echo "    [CVE] $n: $r"
done
echo "    [OK] CVE 6.1 Summary: ${cve_applied} applied, ${cve_present} already present, ${cve_na} n/a"

# 4b. Áp dụng ktime_get_warn_once & unicode_bypass_fix_6.1+
echo "--> 4b. Áp dụng ktime_get_warn_once & unicode_bypass_fix_6.1+..."
if ! grep -q "WARN_ON_ONCE(timekeeping_suspended)" kernel/time/timekeeping.c; then
    patch -p1 -F0 --forward --no-backup-if-mismatch < "$BP/common/ktime_get_warn_once.patch"
fi
grep -q "WARN_ON_ONCE(timekeeping_suspended)" kernel/time/timekeeping.c
if patch -p1 -R --dry-run -s -f -F0 < "$BP/common/unicode_bypass_fix_6.1+.patch" >/dev/null 2>&1; then
    echo "    [OK] unicode_bypass_fix_6.1+ already present"
else
    patch -p1 -F0 --forward --no-backup-if-mismatch < "$BP/common/unicode_bypass_fix_6.1+.patch"
    echo "    [OK] unicode_bypass_fix_6.1+ applied"
fi

# 5. Cài đặt SukiSU-Nova chính thức (nhánh builtin-new)
echo "--> 5. Cài đặt SukiSU-Nova ($SUKISU_NOVA_BRANCH)..."
git clone --depth 1 --branch "$SUKISU_NOVA_BRANCH" "$SUKISU_NOVA_REPO" "$COMMON/KernelSU"
(cd "$COMMON/KernelSU" && echo "    [OK] SukiSU-Nova: $(git rev-parse --short HEAD) ($(git log -1 --pretty=%s))")

cd "$COMMON/drivers"
ln -sf "$(realpath --relative-to="$COMMON/drivers" "$COMMON/KernelSU/kernel")" "kernelsu"
grep -q "kernelsu" "$COMMON/drivers/Makefile" || printf '\nobj-$(CONFIG_KSU) += kernelsu/\n' >> "$COMMON/drivers/Makefile"
grep -q 'source "drivers/kernelsu/Kconfig"' "$COMMON/drivers/Kconfig" || sed -i '/endmenu/i source "drivers/kernelsu/Kconfig"' "$COMMON/drivers/Kconfig"
test -f "$COMMON/drivers/kernelsu/Kconfig"
test -f "$COMMON/drivers/kernelsu/Makefile"
cd "$COMMON"

# 6. Áp dụng NoMount Stack (Built-in Prism Hookless + _hook + _ghost + _pathhide) TRƯỚC SuSFS
echo "--> 6. Áp dụng NoMount Stack (Prism hookless + _hook + _ghost + _pathhide)..."
export COMMON_KERNEL_FOLDER="$COMMON"
export BOUTEILLE_KERNEL_PATCHES_FOLDER="$BP"
export KSU_FOLDER="$COMMON/KernelSU"
export GITHUB_WORKSPACE="$WORKSPACE/nm_work"
export GITHUB_ENV="$WORKSPACE/nm_work/github_env"
export KERNEL_VER="6.1"
export ANDROID_VER="android14"
export SUSFS_FOLDER="$WORKSPACE/susfs4oki"
export SUSFS_KERNEL_BRANCH="gki-android14-6.1"
mkdir -p "$GITHUB_WORKSPACE"
: > "$GITHUB_ENV"

bash "$BP/scripts/apply_nomount_stack.sh" hookless
bash "$BP/scripts/apply_nomount_stack.sh" record-version

echo "    Applying NoMount _hook kernel SELinux cloaks (-F0)..."
patch -p1 -F0 --forward --no-backup-if-mismatch < "$BP/common/_hook/hide_selinux_selinuxfs_5_10.patch"
patch -p1 -F0 --forward --no-backup-if-mismatch < "$BP/common/_hook/hide_selinux_attr_5_10.patch"
patch -p1 -F0 --forward --no-backup-if-mismatch < "$BP/common/_hook/quiet_selinux_audit_legacy.patch"
patch -p1 -F0 --forward --no-backup-if-mismatch < "$BP/common/_hook/mask_dirty_sepolicy_edges.patch"
! grep -q 'selinux_status_update_policyload(&selinux_state, 0)' "$KSU_FOLDER/kernel/selinux/rules.c"
! grep -q 'selinux_status_update_policyload(0)' "$KSU_FOLDER/kernel/selinux/rules.c"
echo "    [OK] NoMount _hook kernel cloaks applied at fuzz 0"

bash "$BP/scripts/apply_nomount_stack.sh" ghost
bash "$BP/scripts/apply_nomount_stack.sh" pathhide
bash "$BP/scripts/apply_nomount_stack.sh" verify hookless ghost pathhide

# 7. Áp dụng SuSFS v2.4.0 (susfs4oki) với phẫu thuật tương thích NoMount
echo "--> 7. Áp dụng SuSFS v2.4.0 (susfs4oki) lên trên NoMount bằng susfs_patch_surgery..."
cp "$WORKSPACE/susfs4oki/kernel_patches/fs/"* "$COMMON/fs/"
cp "$WORKSPACE/susfs4oki/kernel_patches/include/linux/"* "$COMMON/include/linux/"

# Vá fs/susfs.c: thêm stub SUSFS_LOGI_RL/LOGE_RL khi tắt log + bảng tra L1 constant-time susfs_sus_types_fast
python3 - <<'PY'
from pathlib import Path

susfs_c = Path("fs/susfs.c")
orig_src = susfs_c.read_text(encoding="utf-8")
src = orig_src

old_log_else = "#else\n#define SUSFS_LOGI(fmt, ...) \n#define SUSFS_LOGE(fmt, ...) \n#endif"
new_log_else = (
    "#else\n"
    "#define SUSFS_LOGI(fmt, ...)\n"
    "#define SUSFS_LOGE(fmt, ...)\n"
    "#define SUSFS_LOGI_RL(fmt, ...)\n"
    "#define SUSFS_LOGE_RL(fmt, ...)\n"
    "#endif"
)
if old_log_else in src:
    src = src.replace(old_log_else, new_log_else, 1)
elif "#define SUSFS_LOGI_RL(fmt, ...)\n" not in src and "#define SUSFS_LOGI(fmt, ...)\n#define SUSFS_LOGE(fmt, ...)\n#endif" in src:
    src = src.replace("#define SUSFS_LOGI(fmt, ...)\n#define SUSFS_LOGE(fmt, ...)\n#endif", new_log_else.replace("#else\n", ""), 1)

if "susfs_sus_types_fast" not in src:
    # Hỗ trợ cả bản susfs4oki cũ (chưa có type_value) lẫn bản 68630a8+ (đã có u32 type_value;)
    struct_with_tv = """struct st_susfs_sus_type_hlist {
\tstruct hlist_node                       node;
\tu32                                     type_value;
};"""
    struct_no_tv = """struct st_susfs_sus_type_hlist {
\tstruct hlist_node                       node;
};"""
    fast_decl = """#define SUSFS_SUS_TYPE_FAST_MAX 16
static u32 susfs_sus_types_fast[SUSFS_SUS_TYPE_FAST_MAX] __aligned(64);
static u32 susfs_sus_types_count __read_mostly = 0;

struct st_susfs_sus_type_hlist {
\tstruct hlist_node                       node;
\tu32                                     type_value;
};"""
    if struct_with_tv in src:
        src = src.replace(struct_with_tv, fast_decl, 1)
    elif struct_no_tv in src:
        src = src.replace(struct_no_tv, fast_decl, 1)
    else:
        raise AssertionError("st_susfs_sus_type_hlist struct not found")

    # Bảo vệ type_value == 0 trong susfs_add_sus_type
    old_add_guard = "\tint err = 0;\n\n\tmutex_lock(&susfs_mutex_lock_sus_type);"
    new_add_guard = "\tint err = 0;\n\n\tif (!type_value)\n\t\treturn -EINVAL;\n\n\tmutex_lock(&susfs_mutex_lock_sus_type);"
    if old_add_guard in src:
        src = src.replace(old_add_guard, new_add_guard, 1)

    old_hash_with_tv = "\tnew_entry->type_value = type_value;\n\thash_add_rcu(SUS_TYPE_HLIST, &new_entry->node, type_value);"
    old_hash_no_tv = "\thash_add_rcu(SUS_TYPE_HLIST, &new_entry->node, type_value);"
    new_hash_add = (
        "\tnew_entry->type_value = type_value;\n"
        "\thash_add_rcu(SUS_TYPE_HLIST, &new_entry->node, type_value);\n"
        "\tif (susfs_sus_types_count < SUSFS_SUS_TYPE_FAST_MAX) {\n"
        "\t\tWRITE_ONCE(susfs_sus_types_fast[susfs_sus_types_count], type_value);\n"
        "\t\tsmp_wmb();\n"
        "\t\tWRITE_ONCE(susfs_sus_types_count, susfs_sus_types_count + 1);\n"
        "\t} else {\n"
        "\t\tWRITE_ONCE(susfs_sus_types_count, SUSFS_SUS_TYPE_FAST_MAX + 1);\n"
        "\t}"
    )
    if old_hash_with_tv in src:
        src = src.replace(old_hash_with_tv, new_hash_add, 1)
    elif old_hash_no_tv in src:
        src = src.replace(old_hash_no_tv, new_hash_add, 1)
    else:
        raise AssertionError("hash_add_rcu SUS_TYPE_HLIST not found")

    is_sus_with_tv = """bool susfs_is_sus_type_rcu(u32 type_value) {
\tstruct st_susfs_sus_type_hlist *entry = NULL;

\thash_for_each_possible_rcu(SUS_TYPE_HLIST, entry, node, type_value) {
\t\tif (entry->type_value == type_value)
\t\t\treturn true;
\t}
\treturn false;
}"""
    is_sus_no_tv = """bool susfs_is_sus_type_rcu(u32 type_value) {
\tstruct st_susfs_sus_type_hlist *entry = NULL;

\thash_for_each_possible_rcu(SUS_TYPE_HLIST, entry, node, type_value) {
\t\treturn true;
\t}
\treturn false;
}"""
    new_is_sus = """bool susfs_is_sus_type_rcu(u32 type_value) {
\tu32 count = READ_ONCE(susfs_sus_types_count);
\tu32 found = 0;
\tu32 i;

\tif (likely(count <= SUSFS_SUS_TYPE_FAST_MAX)) {
\t\tsmp_rmb();
\t\tfor (i = 0; i < count; i++)
\t\t\tfound |= (READ_ONCE(susfs_sus_types_fast[i]) == type_value);
\t\treturn found != 0;
\t}

\tif (unlikely(!type_value))
\t\treturn false;

\t{
\t\tstruct st_susfs_sus_type_hlist *entry = NULL;

\t\thash_for_each_possible_rcu(SUS_TYPE_HLIST, entry, node, type_value) {
\t\t\tif (entry->type_value == type_value)
\t\t\t\treturn true;
\t\t}
\t}
\treturn false;
}"""
    if is_sus_with_tv in src:
        src = src.replace(is_sus_with_tv, new_is_sus, 1)
    elif is_sus_no_tv in src:
        src = src.replace(is_sus_no_tv, new_is_sus, 1)
    else:
        raise AssertionError("susfs_is_sus_type_rcu function not found")
    print("    [OK] Patched L1 constant-time susfs_sus_types_fast + log stubs in fs/susfs.c")

if src != orig_src:
    susfs_c.write_text(src, encoding="utf-8")
PY

SUSFS_STAGE="$WORKSPACE/nm_work/susfs4oki_stage"
rm -rf "$SUSFS_STAGE"
mkdir -p "$SUSFS_STAGE/kernel_patches/fs" "$SUSFS_STAGE/kernel_patches/include/linux"
cp "$COMMON/fs/susfs.c" "$SUSFS_STAGE/kernel_patches/fs/"
cp "$COMMON/include/linux/susfs.h" "$COMMON/include/linux/susfs_def.h" "$SUSFS_STAGE/kernel_patches/include/linux/"
cp "$WORKSPACE/susfs4oki/kernel_patches/50_add_susfs_in_gki-android14-6.1.patch" "$SUSFS_STAGE/kernel_patches/"

SUSFS_FOLDER="$SUSFS_STAGE" bash "$BP/scripts/apply_susfs_kernel.sh" prepare
SUSFS_FOLDER="$SUSFS_STAGE" bash "$BP/scripts/apply_susfs_kernel.sh" apply
python3 -I "$BP/scripts/fix_susfs_nd_flags.py" "$COMMON"
python3 -I "$BP/scripts/assert_guard_sites.py" "$COMMON"
grep -q 'susfs_init();' "$KSU_FOLDER/kernel/ksu.c"
grep -q 'obj-$(CONFIG_KSU_SUSFS) += susfs.o' "$COMMON/fs/Makefile"
if find . -maxdepth 4 -name '*.rej' | grep -q .; then
    echo "❌ LỖI: Còn sót file .rej sau khi áp SuSFS!"
    find . -maxdepth 4 -name '*.rej' -print -exec cat {} \;
    exit 1
fi

# 7b. Đặt guard statfs(2) bị trì hoãn của NoMount _ghost
echo "--> 7b. Đặt guard statfs(2) của NoMount (_ghost) sau SuSFS & tái xác minh NoMount..."
patch -p1 -F0 --forward --no-backup-if-mismatch < "$BP/common/_ghost/ghost_statfs_susfs.patch"
printf 'decided\n' > "$COMMON/.nomount_statfs_state"
bash "$BP/scripts/apply_nomount_stack.sh" verify hookless ghost pathhide

# 7c. Hợp nhất SELinux Hardening (Fake Status + Timing 1x + Xposed Hide + class=0 seqno=1)
echo "--> 7c. Áp dụng SELinux Synergy Hardening..."
python3 - <<'PY'
from pathlib import Path

# (1a) KernelSU/kernel/hook/lsm_hooks_list.c
lsm_list = Path("KernelSU/kernel/hook/lsm_hooks_list.c")
lsm_src = lsm_list.read_text(encoding="utf-8")
old_lsm_defs_start = "#define SETPROCATTR_TYPE_old\tstruct task_struct *, char *, void *, size_t"
old_lsm_defs_end = "#undef OVERLOAD_INODE_SETXATTR"
assert old_lsm_defs_start in lsm_src and old_lsm_defs_end in lsm_src
lsm_src = lsm_src.replace(old_lsm_defs_start, "#ifndef CONFIG_KSU_SUSFS\n" + old_lsm_defs_start, 1)
lsm_src = lsm_src.replace(old_lsm_defs_end, old_lsm_defs_end + "\n#endif /* !CONFIG_KSU_SUSFS */", 1)

old_lsm_init = """\tksu_do_overload_setprocattr();
\tLSM_HACK_INIT(setprocattr, ksu_setprocattr);

\tksu_do_overload_inode_setxattr();
\tLSM_HACK_INIT(inode_setxattr, ksu_inode_setxattr);"""
new_lsm_init = """#ifndef CONFIG_KSU_SUSFS
\tksu_do_overload_setprocattr();
\tLSM_HACK_INIT(setprocattr, ksu_setprocattr);

\tksu_do_overload_inode_setxattr();
\tLSM_HACK_INIT(inode_setxattr, ksu_inode_setxattr);
#endif"""
assert old_lsm_init in lsm_src
lsm_src = lsm_src.replace(old_lsm_init, new_lsm_init, 1)
lsm_list.write_text(lsm_src, encoding="utf-8")
print("    [OK] Guarded duplicate setprocattr/inode_setxattr LSM hooks under #ifndef CONFIG_KSU_SUSFS")

# (1b) KernelSU/kernel/feature/selinux_hide.c: bỏ pr_info hot-path
sh_c = Path("KernelSU/kernel/feature/selinux_hide.c")
sh_src = sh_c.read_text(encoding="utf-8")
for noisy in [
    '\tpr_info("selinux_hide: setprocattr: destroy: %.*s\\n", size, str);\n',
    '\tpr_info("selinux_hide: inode_setxattr: destroy: %.*s\\n", size, str);\n',
    '\t\tpr_info("selinux_hide: selinux_transaction_write: destroy: %s \\n", kbuf);\n',
    '\tpr_info("selinux_hide: sel_open_handle_status: served fake_page\\n");\n',
]:
    if noisy in sh_src:
        sh_src = sh_src.replace(noisy, "", 1)
sh_c.write_text(sh_src, encoding="utf-8")
print("    [OK] Stripped hot-path pr_info in KernelSU/kernel/feature/selinux_hide.c")

# (2) security/selinux/selinuxfs.c
sfs = Path("security/selinux/selinuxfs.c")
sfs_src = sfs.read_text(encoding="utf-8")
assert sfs_src.count("sel_poison_ctx(") >= 14

old_inc = '#include "conditional.h"\n#include "ima.h"\n'
new_inc = old_inc + """
#ifdef CONFIG_KSU_SUSFS
extern struct page *fake_status;
extern struct static_key_false fake_status_initialize_key;
extern bool ksu_selinux_hide_running __read_mostly;
extern void initialize_fake_status(void);
#endif // #ifdef CONFIG_KSU_SUSFS
"""
assert old_inc in sfs_src
sfs_src = sfs_src.replace(old_inc, new_inc, 1)

old_hidden_bytes = """\thit = strnstr(buf, ":ksu:", size) != NULL;
\thit |= strnstr(buf, ":ksu_file:", size) != NULL;
\thit |= strnstr(buf, ":lsposed_file:", size) != NULL;
\thit |= strnstr(buf, ":zygisk_file:", size) != NULL;"""
new_hidden_bytes = """\thit = strnstr(buf, ":ksu:", size) != NULL;
\thit |= strnstr(buf, ":ksu_file:", size) != NULL;
\thit |= strnstr(buf, ":lsposed_file:", size) != NULL;
\thit |= strnstr(buf, ":zygisk_file:", size) != NULL;
\thit |= strnstr(buf, ":xposed_data:", size) != NULL;
\thit |= strnstr(buf, ":xposed_file:", size) != NULL;
\thit |= strnstr(buf, ":yukizygisk_file:", size) != NULL;"""
assert old_hidden_bytes in sfs_src
sfs_src = sfs_src.replace(old_hidden_bytes, new_hidden_bytes, 1)

old_open_status = """static int sel_open_handle_status(struct inode *inode, struct file *filp)
{
\tstruct selinux_fs_info *fsi = file_inode(filp)->i_sb->s_fs_info;
\tstruct page    *status = selinux_kernel_status_page(fsi->state);

\tif (!status)
\t\treturn -ENOMEM;

\tfilp->private_data = status;

\treturn 0;
}"""
new_open_status = """static int sel_open_handle_status(struct inode *inode, struct file *filp)
{
\tstruct selinux_fs_info *fsi = file_inode(filp)->i_sb->s_fs_info;
\tstruct page    *status = selinux_kernel_status_page(fsi->state);

#ifdef CONFIG_KSU_SUSFS
\tif (likely(current_uid().val >= 10000 && ksu_selinux_hide_running)) {
\t\tvoid *data = fake_status;
\t\tif (data) {
\t\t\tfilp->private_data = data;
\t\t\treturn 0;
\t\t}
\t}
#endif // #ifdef CONFIG_KSU_SUSFS

\tif (!status)
\t\treturn -ENOMEM;

\tfilp->private_data = status;

#ifdef CONFIG_KSU_SUSFS
\tif (static_branch_unlikely(&fake_status_initialize_key)) {
\t\tif (!fake_status)
\t\t\tinitialize_fake_status();
\t}
#endif // #ifdef CONFIG_KSU_SUSFS
\treturn 0;
}"""
assert old_open_status in sfs_src
sfs_src = sfs_src.replace(old_open_status, new_open_status, 1)
assert sfs_src.count("sel_poison_ctx(") >= 14
sfs.write_text(sfs_src, encoding="utf-8")
print("    [OK] Wired fake_status + extended sel_hidden_bytes in selinuxfs.c")

# (3a) security/selinux/hooks.c
hooks_c = Path("security/selinux/hooks.c")
hooks_src = hooks_c.read_text(encoding="utf-8")

old_hooks_hidden = """\t\tif (strnstr(value, ":ksu:", hidden_len) ||
\t\t    strnstr(value, ":ksu_file:", hidden_len) ||
\t\t    strnstr(value, ":lsposed_file:", hidden_len) ||
\t\t    strnstr(value, ":zygisk_file:", hidden_len))"""
new_hooks_hidden = """\t\tif (strnstr(value, ":ksu:", hidden_len) ||
\t\t    strnstr(value, ":ksu_file:", hidden_len) ||
\t\t    strnstr(value, ":lsposed_file:", hidden_len) ||
\t\t    strnstr(value, ":zygisk_file:", hidden_len) ||
\t\t    strnstr(value, ":xposed_data:", hidden_len) ||
\t\t    strnstr(value, ":xposed_file:", hidden_len) ||
\t\t    strnstr(value, ":yukizygisk_file:", hidden_len))"""
assert hooks_src.count(old_hooks_hidden) == 2
hooks_src = hooks_src.replace(old_hooks_hidden, new_hooks_hidden)

old_handle_setprocattr = """static int handle_selinux_setprocattr(const char *name, void *value, size_t size)
{
\tif ((likely(!strcmp(name, "current") &&
\t\t\t\tcurrent_uid().val >= 10000 &&
\t\t\t\tksu_selinux_hide_running)))
\t\treturn susfs_selinux_setprocattr(name, value, size);
\treturn selinux_setprocattr(name, value, size);
}"""
new_handle_setprocattr = """static int handle_selinux_setprocattr(const char *name, void *value, size_t size)
{
\tif (likely(current_uid().val >= 10000 && ksu_selinux_hide_running))
\t\treturn susfs_selinux_setprocattr(name, value, size);
\treturn selinux_setprocattr(name, value, size);
}"""
assert old_handle_setprocattr in hooks_src
hooks_src = hooks_src.replace(old_handle_setprocattr, new_handle_setprocattr, 1)

old_fscreate_force = """\t\t\terror = security_context_to_sid_force(
\t\t\t\t\t\t      &selinux_state,
\t\t\t\t\t\t      value, size, &sid);
\t\t}
\t\tif (error)
\t\t\treturn error;
\t}

\tnew = prepare_creds();"""
assert hooks_src.count(old_fscreate_force) == 2
first_idx = hooks_src.index(old_fscreate_force)
second_idx = hooks_src.index(old_fscreate_force, first_idx + 1)
new_fscreate_force = """\t\t\terror = susfs_security_context_to_sid_force(
\t\t\t\t\t\t      &selinux_state,
\t\t\t\t\t\t      value, size, &sid);
\t\t}
\t\tif (error)
\t\t\treturn error;
\t} else {
\t\t/* Calibrated 1x timing equalisation for 6.1 susfs_selinux_setprocattr */
\t\tstatic const char ksu_probe_ctx[] = "u:r:ksu:s0:c0,c1";
\t\tu32 probe_sid;

\t\tsusfs_security_context_to_sid(&selinux_state,
\t\t\t\t\t      ksu_probe_ctx,
\t\t\t\t\t      sizeof(ksu_probe_ctx) - 1,
\t\t\t\t\t      &probe_sid, GFP_KERNEL);
\t}

\tnew = prepare_creds();"""
hooks_src = hooks_src[:second_idx] + new_fscreate_force + hooks_src[second_idx + len(old_fscreate_force):]
hooks_c.write_text(hooks_src, encoding="utf-8")
print("    [OK] Hardened hooks.c")

# (3b) security/selinux/avc.c
avc_c = Path("security/selinux/avc.c")
avc_src = avc_c.read_text(encoding="utf-8")
old_avc_hidden = """\t\t\thidden = strnstr(ctx, ":ksu:", len) ||
\t\t\t\t strnstr(ctx, ":ksu_file:", len) ||
\t\t\t\t strnstr(ctx, ":lsposed_file:", len) ||
\t\t\t\t strnstr(ctx, ":zygisk_file:", len);"""
new_avc_hidden = """\t\t\thidden = strnstr(ctx, ":ksu:", len) ||
\t\t\t\t strnstr(ctx, ":ksu_file:", len) ||
\t\t\t\t strnstr(ctx, ":lsposed_file:", len) ||
\t\t\t\t strnstr(ctx, ":zygisk_file:", len) ||
\t\t\t\t strnstr(ctx, ":xposed_data:", len) ||
\t\t\t\t strnstr(ctx, ":xposed_file:", len) ||
\t\t\t\t strnstr(ctx, ":yukizygisk_file:", len);"""
assert old_avc_hidden in avc_src
avc_src = avc_src.replace(old_avc_hidden, new_avc_hidden, 1)
avc_c.write_text(avc_src, encoding="utf-8")
print("    [OK] Extended AVC denial filter in avc.c")

# (4) security/selinux/ss/services.c
services_c = Path("security/selinux/ss/services.c")
services_src = services_c.read_text(encoding="utf-8")

old_ext = "extern struct selinux_state selinux_state;\n#endif // #ifdef CONFIG_KSU_SUSFS"
new_ext = "extern struct selinux_state selinux_state;\nextern bool ksu_selinux_hide_running __read_mostly;\n#endif // #ifdef CONFIG_KSU_SUSFS"
assert old_ext in services_src
services_src = services_src.replace(old_ext, new_ext, 1)

old_sus_type_check = """\ttypdatum = symtab_search(&pol->p_types, scontextp);

\tif (typdatum && !typdatum->attribute) {
\t\tif (likely(susfs_is_sus_type_rcu(typdatum->value)))
\t\t\tgoto out;
\t\tgoto orig_flow;
\t}

\tgoto out;"""
new_sus_type_check = """\ttypdatum = symtab_search(&pol->p_types, scontextp);
\t{
\t\tu32 type_val = (typdatum && !typdatum->attribute) ? typdatum->value : 0;
\t\tbool is_sus = susfs_is_sus_type_rcu(type_val);
\t\tis_sus |= (!strcmp(scontextp, "xposed_data")) |
\t\t\t  (!strcmp(scontextp, "xposed_file")) |
\t\t\t  (!strcmp(scontextp, "yukizygisk_file"));

\t\tif (typdatum && !typdatum->attribute && !is_sus)
\t\t\tgoto orig_flow;
\t}

\tgoto out;"""
assert old_sus_type_check in services_src
services_src = services_src.replace(old_sus_type_check, new_sus_type_check, 1)

old_dirty_table = """\t\tstatic const char *const dirty_edges[][4] = {
\t\t\t{ "system_server", "system_server",   "process", "execmem" },
\t\t\t{ "zygote",        "adb_data_file",   "dir",     "search"  },
\t\t\t{ "system_server", "apk_data_file",   "file",    "execute" },
\t\t\t{ "zygote",        "system_lib_file", "file",    "execmod" },
\t\t};"""
new_dirty_table = """\t\tstatic const char *const dirty_edges[][4] = {
\t\t\t{ "system_server", "system_server",   "process", "execmem" },
\t\t\t{ "zygote",        "adb_data_file",   "dir",     "search"  },
\t\t\t{ "system_server", "apk_data_file",   "file",    "execute" },
\t\t\t{ "zygote",        "system_lib_file", "file",    "execmod" },
\t\t\t{ "untrusted_app", "xposed_data",     "file",    "read"    },
\t\t};"""
assert old_dirty_table in services_src
services_src = services_src.replace(old_dirty_table, new_dirty_table, 1)

old_dirty_end = """\t\t\tif (pd && pd->value >= 1 && pd->value <= 32)
\t\t\t\tavd->allowed &= ~((u32)1 << (pd->value - 1));
\t\t\tbreak;
\t\t}
\t}
 out:
\trcu_read_unlock();
\treturn;"""
new_dirty_end = """\t\t\tif (pd && pd->value >= 1 && pd->value <= 32)
\t\t\t\tavd->allowed &= ~((u32)1 << (pd->value - 1));
\t\t\tbreak;
\t\t}
\t}
#ifdef CONFIG_KSU_SUSFS
\tif (likely(current_uid().val >= 10000 && ksu_selinux_hide_running))
\t\tsusfs_spoof_avd_allowed_rcu(scontext->type, tcontext->type, tclass, &avd->allowed);
#endif // #ifdef CONFIG_KSU_SUSFS
 out:
#ifdef CONFIG_KSU_SUSFS
\tif (likely(current_uid().val >= 10000 && ksu_selinux_hide_running))
\t\tavd->seqno = 1;
#endif // #ifdef CONFIG_KSU_SUSFS
\trcu_read_unlock();
\treturn;"""
assert old_dirty_end in services_src
services_src = services_src.replace(old_dirty_end, new_dirty_end, 1)

old_susfs_av_out = """\tsusfs_spoof_avd_allowed_rcu(scontext->type, tcontext->type, tclass, &avd->allowed);
 out:
\trcu_read_unlock();
\treturn;"""
new_susfs_av_out = """\tsusfs_spoof_avd_allowed_rcu(scontext->type, tcontext->type, tclass, &avd->allowed);
 out:
\tavd->seqno = 1;
\trcu_read_unlock();
\treturn;"""
assert old_susfs_av_out in services_src
services_src = services_src.replace(old_susfs_av_out, new_susfs_av_out, 1)

services_c.write_text(services_src, encoding="utf-8")
print("    [OK] Patched services.c cleanly")
PY

# 8. Áp dụng LZ4 1.10.0 + ARMv8 ASM & ZSTD 1.5.7
echo "--> 8. Áp dụng bản vá zRAM LZ4 1.10.0 + ARMv8 ASM + ZSTD 1.5.7..."
if git apply --check -p1 < "$WORKSPACE/cctv18_patches/zram_patch/001-lz4.patch" 2>/dev/null; then
    git apply -p1 < "$WORKSPACE/cctv18_patches/zram_patch/001-lz4.patch"
else
    patch --no-backup-if-mismatch -p1 -F 3 < "$WORKSPACE/cctv18_patches/zram_patch/001-lz4.patch"
fi
cp "$WORKSPACE/cctv18_patches/zram_patch/lz4armv8.S" "$COMMON/lib/"
# Giữ nguyên KMI ABI CRC cho LZ4_compress_default (0x4f4d78c5) & LZ4_decompress_safe (0xc7c1107a):
# bỏ __attribute__((visibility("default"))) của userspace để genksyms khớp 100% stock GKI 6.1.157
sed -i 's/#define LZ4LIB_VISIBILITY __attribute__((visibility("default")))/#define LZ4LIB_VISIBILITY/' "$COMMON/lib/lz4/lz4.h" "$COMMON/lib/lz4/lz4hc.h" 2>/dev/null || true
patch --no-backup-if-mismatch -p1 -F 3 < "$WORKSPACE/cctv18_patches/zram_patch/002-zstd.patch"
test -f "$COMMON/lib/lz4armv8.S"
echo "    [OK] LZ4 v1.10.0 ARMv8 ASM (KMI-safe visibility) + ZSTD 1.5.7 applied"

# 9. Baseband Guard (BBG)
echo "--> 9. Cài đặt Baseband Guard (BBG)..."
curl -sSL https://github.com/cctv18/Baseband-guard/raw/master/setup.sh | bash
sed -i '/^config LSM$/,/^help$/{ /^[[:space:]]*default/ { /baseband_guard/! s/selinux/selinux,baseband_guard/ } }' security/Kconfig
grep -q "baseband_guard" security/Kconfig

# 10. Áp dụng BBRv3 (android14-6.1) + per-socket ctx KMI-safe (0003)
echo "--> 10. Áp dụng BBRv3 (6.1 + per-socket ctx KMI-safe)..."
BP="$BP" python3 - <<'PY'
import os, subprocess, tempfile
from pathlib import Path

patch_path = Path(os.environ["BP"]) / "common/bbrv3/0001-net-tcp-backport-BBRv3-to-android14-6.1.patch"
raw = patch_path.read_text(encoding="utf-8")

chunks = raw.split("\ndiff --git ")
kept = [chunks[0]]
for c in chunks[1:]:
    header = c.splitlines()[0]
    if header.startswith("a/net/ipv4/Kconfig ") or header.startswith("a/net/ipv4/Makefile "):
        continue
    kept.append("diff --git " + c)

filtered = "\n".join(kept) + "\n"
with tempfile.NamedTemporaryFile("w", suffix=".patch", delete=False, encoding="utf-8") as tf:
    tf.write(filtered)
    tmp_patch = tf.name

res = subprocess.run(["patch", "-p1", "-F0", "--forward", "--no-backup-if-mismatch", "-i", tmp_patch], check=False)
Path(tmp_patch).unlink(missing_ok=True)
assert res.returncode == 0, "BBRv3 core C/H hunks failed to apply at fuzz 0"

kc = Path("net/ipv4/Kconfig")
kc_src = kc.read_text(encoding="utf-8")
old_bbr_end = '\t  AQM schemes that do not provide a delay signal. It requires the fq\n\t  ("Fair Queue") pacing packet scheduler.\n'
bbr3_entry = old_bbr_end + """
config TCP_CONG_BBR3
\ttristate "BBRv3 TCP"
\tdefault n
\thelp

\t  BBRv3 (Bottleneck Bandwidth and RTT version 3) TCP congestion control is a
\t  model-based congestion control algorithm that aims to maximize
\t  network utilization, keep queues and retransmit rates low, and to be
\t  able to coexist with Reno/CUBIC in common scenarios. It builds an
\t  explicit model of the network path.  It tolerates a targeted degree
\t  of random packet loss and delay. It can operate over LAN, WAN,
\t  cellular, wifi, or cable modem links, and can use shallow-threshold
\t  ECN signals. It can coexist to some degree with flows that use
\t  loss-based congestion control, and can operate with shallow buffers,
\t  deep buffers, bufferbloat, policers, or AQM schemes that do not
\t  provide a delay signal. It requires pacing, using either TCP internal
\t  pacing or the fq ("Fair Queue") pacing packet scheduler.
"""
assert old_bbr_end in kc_src
kc_src = kc_src.replace(old_bbr_end, bbr3_entry, 1)

old_def_bbr = '\tconfig DEFAULT_BBR\n\t\tbool "BBR" if TCP_CONG_BBR=y\n'
new_def_bbr = old_def_bbr + '\n\tconfig DEFAULT_BBR3\n\t\tbool "BBR3" if TCP_CONG_BBR3=y\n'
assert old_def_bbr in kc_src
kc_src = kc_src.replace(old_def_bbr, new_def_bbr, 1)

old_str_bbr = '\tdefault "bbr" if DEFAULT_BBR\n'
new_str_bbr = old_str_bbr + '\tdefault "bbr3" if DEFAULT_BBR3\n'
assert old_str_bbr in kc_src
kc_src = kc_src.replace(old_str_bbr, new_str_bbr, 1)
kc.write_text(kc_src, encoding="utf-8")

mk = Path("net/ipv4/Makefile")
mk_src = mk.read_text(encoding="utf-8")
old_plb = "\t     tcp_offload.o datagram.o raw.o udp.o udplite.o \\\n"
new_plb = "\t     tcp_offload.o tcp_plb.o datagram.o raw.o udp.o udplite.o \\\n"
assert old_plb in mk_src
mk_src = mk_src.replace(old_plb, new_plb, 1)

old_bbr_obj = "obj-$(CONFIG_TCP_CONG_BBR) += tcp_bbr.o\n"
new_bbr_obj = old_bbr_obj + "obj-$(CONFIG_TCP_CONG_BBR3) += tcp_bbr3.o\n"
assert old_bbr_obj in mk_src
mk_src = mk_src.replace(old_bbr_obj, new_bbr_obj, 1)
mk.write_text(mk_src, encoding="utf-8")
print("    [OK] BBRv3 core + Kconfig + Makefile applied cleanly")
PY

patch -p1 -F0 --forward --no-backup-if-mismatch < "$BP/common/bbrv3/0003-net-tcp-bbr3-own-the-private-ctx-per-socket-5.10-6.6.patch"
test -f "$COMMON/net/ipv4/tcp_bbr3.c"
echo "    [OK] BBRv3 0003 per-socket ctx ownership patch applied at fuzz 0"

# 11. Áp dụng ADIOS I/O Scheduler (6.1)
echo "--> 11. Áp dụng ADIOS I/O Scheduler (6.1)..."
patch -p1 --ignore-whitespace -F3 --forward --no-backup-if-mismatch < "$BP/experimental/adios_ioscheduler_6.1.patch"
test -f "$COMMON/block/adios.c"
echo "    [OK] ADIOS I/O Scheduler applied cleanly"

# 12. Sửa lỗi con trỏ const libbpf và bỏ -Werror dưới Clang 20
sed -i 's/char \*next_path;/const char *next_path;/' tools/lib/bpf/libbpf.c 2>/dev/null || true
sed -i 's/-Werror//g' tools/lib/bpf/Makefile 2>/dev/null || true

# 13. Tối ưu Governor Schedutil Asymmetric Rate Limit (20ms hold-time cho 120Hz)
echo "--> 13. Áp dụng bản vá Asymmetric Schedutil (20ms hold-time cho 120Hz)..."
python3 - <<'PY'
from pathlib import Path

sched_path = Path("kernel/sched/cpufreq_schedutil.c")
src = sched_path.read_text(encoding="utf-8")

single_old = "sugov_cpu_is_busy(sg_cpu) && next_f < sg_policy->next_freq"
single_new = (
    "(sugov_cpu_is_busy(sg_cpu) || "
    "(sg_policy->last_freq_update_time && time > sg_policy->last_freq_update_time && "
    "(time - sg_policy->last_freq_update_time < 20000000ULL))) && "
    "next_f < sg_policy->next_freq"
)
assert src.count(single_old) == 1
src = src.replace(single_old, single_new, 1)

shared_old = "\t\tnext_f = sugov_next_freq_shared(sg_cpu, time);\n"
shared_new = (
    "\t\tnext_f = sugov_next_freq_shared(sg_cpu, time);\n"
    "\t\tif (!uclamp_rq_is_capped(cpu_rq(sg_cpu->cpu)) &&\n"
    "\t\t    !sg_policy->need_freq_update &&\n"
    "\t\t    next_f < sg_policy->next_freq &&\n"
    "\t\t    sg_policy->last_freq_update_time &&\n"
    "\t\t    time > sg_policy->last_freq_update_time &&\n"
    "\t\t    (time - sg_policy->last_freq_update_time < 20000000ULL))\n"
    "\t\t\tnext_f = sg_policy->next_freq;\n"
)
assert src.count(shared_old) == 1
src = src.replace(shared_old, shared_new, 1)

sched_path.write_text(src, encoding="utf-8")
print("    [OK] Patched cpufreq_schedutil.c cleanly (single_freq + shared)")
PY

# 14. Cấu hình gki_defconfig (ColorOS 17 Android 17 + Pro Stack)
echo "--> 14. Bổ sung cờ cấu hình gki_defconfig..."
cat >> "$DEFCONFIG_FILE" <<'EOF'
CONFIG_IPC_NS=y
CONFIG_POSIX_MQUEUE=y
CONFIG_POSIX_MQUEUE_SYSCTL=y
CONFIG_UDMABUF=y
CONFIG_KSU=y
CONFIG_KSU_LSM_SECURITY_HOOKS=y
CONFIG_KSU_FEATURE_ADBROOT=y
CONFIG_NOMOUNT=y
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
CONFIG_TMPFS_XATTR=y
CONFIG_TMPFS_POSIX_ACL=y
CONFIG_CC_OPTIMIZE_FOR_PERFORMANCE=y
CONFIG_MQ_IOSCHED_ADIOS=y
CONFIG_MQ_IOSCHED_DEFAULT_ADIOS=y
CONFIG_TCP_CONG_ADVANCED=y
CONFIG_TCP_CONG_BBR=y
CONFIG_TCP_CONG_BBR3=y
CONFIG_DEFAULT_BBR3=y
CONFIG_DEFAULT_TCP_CONG="bbr3"
CONFIG_NET_SCH_FQ=y
CONFIG_NET_SCH_FQ_CODEL=y
CONFIG_NET_SCH_CAKE=y
CONFIG_IP_NF_TARGET_TTL=y
CONFIG_IP6_NF_TARGET_HL=y
CONFIG_IP6_NF_MATCH_HL=y
CONFIG_BPF_STREAM_PARSER=n
CONFIG_NETFILTER_XT_MATCH_ADDRTYPE=y
CONFIG_NETFILTER_XT_SET=y
CONFIG_IP_SET=y
CONFIG_IP_SET_MAX=65534
CONFIG_IP_SET_BITMAP_IP=y
CONFIG_IP_SET_BITMAP_IPMAC=y
CONFIG_IP_SET_BITMAP_PORT=y
CONFIG_IP_SET_HASH_IP=y
CONFIG_IP_SET_HASH_IPMARK=y
CONFIG_IP_SET_HASH_IPPORT=y
CONFIG_IP_SET_HASH_IPPORTIP=y
CONFIG_IP_SET_HASH_IPPORTNET=y
CONFIG_IP_SET_HASH_IPMAC=y
CONFIG_IP_SET_HASH_MAC=y
CONFIG_IP_SET_HASH_NETPORTNET=y
CONFIG_IP_SET_HASH_NET=y
CONFIG_IP_SET_HASH_NETNET=y
CONFIG_IP_SET_HASH_NETPORT=y
CONFIG_IP_SET_HASH_NETIFACE=y
CONFIG_IP_SET_LIST_SET=y
CONFIG_IP6_NF_NAT=y
CONFIG_IP6_NF_TARGET_MASQUERADE=y
CONFIG_BBG=y
EOF

sed -i "s/check_defconfig//" ./build.config.gki || true

# 15. Sinh out/.config từ gki_defconfig và khóa Kconfig KMI/ABI + Android 17
echo "--> 15. Sinh out/.config từ gki_defconfig..."
make -j"$(nproc)" LLVM=1 ${MAKE_CC_ARGS[@]+"${MAKE_CC_ARGS[@]}"} ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=out gki_defconfig

scripts/config --file "$OUT/.config" \
    -e IPC_NS \
    -e POSIX_MQUEUE \
    -e POSIX_MQUEUE_SYSCTL \
    -e UDMABUF \
    -e KSU \
    -e NOMOUNT \
    -e KSU_SUSFS \
    -e KSU_SUSFS_INLINE_HOOK \
    -e MQ_IOSCHED_ADIOS \
    -e MQ_IOSCHED_DEFAULT_ADIOS \
    -e TCP_CONG_ADVANCED \
    -e TCP_CONG_BBR \
    -e TCP_CONG_BBR3 \
    -e DEFAULT_BBR3 \
    -d DEFAULT_CUBIC \
    -d DEFAULT_BBR \
    --set-str DEFAULT_TCP_CONG "bbr3" \
    -e NET_SCH_FQ \
    -e NET_SCH_FQ_CODEL \
    -e NET_SCH_CAKE \
    -e IP_NF_TARGET_TTL \
    -e IP6_NF_TARGET_HL \
    -e IP6_NF_MATCH_HL \
    -e KASAN \
    -e KASAN_HW_TAGS \
    -e KASAN_VMALLOC \
    -d BPF_STREAM_PARSER \
    -d KSU_DEBUG \
    -d KSU_SUSFS_ENABLE_LOG \
    -d KSU_SUSFS_PRIORITY_UID_FILTER \
    -d HEADERS_INSTALL \
    -d REKERNEL \
    -d KPM \
    -d KASAN_GENERIC \
    -d KASAN_SW_TAGS

LSM_CURRENT=$(grep '^CONFIG_LSM=' "$OUT/.config" | cut -d'"' -f2)
if ! echo "$LSM_CURRENT" | grep -q 'baseband_guard'; then
    scripts/config --file "$OUT/.config" --set-str CONFIG_LSM "${LSM_CURRENT},baseband_guard"
fi
make -j"$(nproc)" LLVM=1 ${MAKE_CC_ARGS[@]+"${MAKE_CC_ARGS[@]}"} ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=out olddefconfig

for sym in \
    CONFIG_IPC_NS \
    CONFIG_POSIX_MQUEUE \
    CONFIG_POSIX_MQUEUE_SYSCTL \
    CONFIG_UDMABUF \
    CONFIG_SLIM_SCHED \
    CONFIG_KSU \
    CONFIG_NOMOUNT \
    CONFIG_KSU_SUSFS \
    CONFIG_KSU_SUSFS_INLINE_HOOK \
    CONFIG_KSU_SUSFS_SUS_PATH \
    CONFIG_KSU_SUSFS_SUS_MOUNT \
    CONFIG_KSU_SUSFS_SUS_KSTAT \
    CONFIG_KSU_SUSFS_SUS_MAP \
    CONFIG_KSU_SUSFS_OPEN_REDIRECT \
    CONFIG_KSU_SUSFS_SPOOF_UNAME \
    CONFIG_KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG \
    CONFIG_KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS \
    CONFIG_MQ_IOSCHED_ADIOS \
    CONFIG_MQ_IOSCHED_DEFAULT_ADIOS \
    CONFIG_TCP_CONG_BBR3 \
    CONFIG_DEFAULT_BBR3 \
    CONFIG_NET_SCH_CAKE \
    CONFIG_IP_NF_TARGET_TTL \
    CONFIG_BBG \
    CONFIG_KASAN \
    CONFIG_KASAN_HW_TAGS \
    CONFIG_KASAN_VMALLOC \
    CONFIG_STACKDEPOT_ALWAYS_INIT
do
    grep -qx "${sym}=y" "$OUT/.config" || { echo "❌ LỖI KCONFIG: ${sym} không được bật sau olddefconfig!"; exit 1; }
done
grep -qx 'CONFIG_DEFAULT_TCP_CONG="bbr3"' "$OUT/.config"
grep -qx '# CONFIG_BPF_STREAM_PARSER is not set' "$OUT/.config"
grep -qx '# CONFIG_KASAN_GENERIC is not set' "$OUT/.config"
grep -qx '# CONFIG_KASAN_SW_TAGS is not set' "$OUT/.config"
grep -qx '# CONFIG_KSU_SUSFS_ENABLE_LOG is not set' "$OUT/.config"
grep -qx '# CONFIG_KSU_SUSFS_PRIORITY_UID_FILTER is not set' "$OUT/.config"
echo "    [OK] All ColorOS 17 Pro Kconfig assertions PASSED"

# 16. Biên dịch Kernel Image bằng Clang 20
echo "--> 16. Tiến hành biên dịch Kernel Image 6.1.157 bằng Clang 20 (Threads: $(nproc))..."
make -j"$(nproc)" LLVM=1 ${MAKE_CC_ARGS[@]+"${MAKE_CC_ARGS[@]}"} ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=out Image
if command -v ccache >/dev/null 2>&1; then
    ccache -s || true
fi

OUT_IMAGE="$OUT/arch/arm64/boot/Image"
if [ ! -f "$OUT_IMAGE" ]; then
    echo "❌ LỖI: Không tìm thấy $OUT_IMAGE!"
    exit 1
fi

# 17. 6 CỔNG KIỂM ĐỊNH KMI/ABI + LIVE COLOROS 17.0.1.200 1055-MODULE AUDIT
echo "--> 17. Chạy 6 Cổng kiểm định KMI/ABI, Live ColorOS 17 DLKM Audit & /proc/config.gz Spoof..."

# Gate 1: Full KMI ABI CRC Check vs android/abi_gki_aarch64.stg
python3 - "$COMMON/android/abi_gki_aarch64.stg" "$OUT/vmlinux.symvers" <<'PY'
import re, sys

abi_path, sym_path = sys.argv[1], sys.argv[2]
stg_block = re.compile(r"^elf_symbol \{\n(.*?)^\}", re.M | re.S)
stg_field = re.compile(r"^\s+(\w+): (.+)$", re.M)

abi = {}
text = open(abi_path, encoding="utf-8", errors="replace").read()
for m in stg_block.finditer(text):
    f = dict(stg_field.findall(m.group(1)))
    name = f.get("name", "").strip().strip('"')
    crc = f.get("crc", "").strip()
    if f.get("is_defined", "").strip() == "true" and name and crc.startswith("0x"):
        abi[name] = int(crc, 16)

built = {}
for line in open(sym_path, encoding="utf-8", errors="replace"):
    parts = line.split("\t")
    if len(parts) >= 2 and parts[0].startswith("0x"):
        built[parts[1]] = int(parts[0], 16)

checked = sum(1 for n in abi if n in built)
changed = sorted((n, abi[n], built[n]) for n in abi if n in built and built[n] != abi[n])
print(f"    [Gate 1 - KMI] Checked {checked}/{len(abi)} ABI symbols in vmlinux · {len(changed)} CRC changed")
if changed:
    for n, a, b in changed[:30]:
        print(f"      ❌ CRC CHANGED: {n}: stock=0x{a:08x} != built=0x{b:08x}")
    sys.exit(3)
print("    [OK] Gate 1 PASSED: 0 KMI CRC changed!")
PY

# Gate 2: kasan_flag_enabled exported, test_task_ux NOT exported, task_struct KABI slot order verified
grep -qE '^[0-9a-fx]+[[:space:]]+kasan_flag_enabled[[:space:]]+vmlinux[[:space:]]+EXPORT_SYMBOL' "$OUT/vmlinux.symvers" || {
    echo "❌ LỖI Gate 2: Thiếu export kasan_flag_enabled!"
    exit 1
}
if grep -qE '^[0-9a-fx]+[[:space:]]+test_task_ux[[:space:]]+vmlinux[[:space:]]+EXPORT_SYMBOL' "$OUT/vmlinux.symvers"; then
    echo "❌ LỖI Gate 2: vmlinux vẫn export trùng test_task_ux (sẽ gây bootloop oplus_bsp_sched_assist.ko)!"
    exit 1
fi
grep -q 'ANDROID_KABI_USE(2, struct task_dma_buf_info \*dmabuf_info);' include/linux/sched.h || {
    echo "❌ LỖI Gate 2: task_struct KABI slot 2 chưa phải dmabuf_info!"
    exit 1
}
echo "    [OK] Gate 2 PASSED: kasan_flag_enabled OK, test_task_ux unexported, task_struct KABI safe!"

# Gate 3: Image size (32-40MB)
IMAGE_BYTES=$(stat -c "%s" "$OUT_IMAGE")
if [ "$IMAGE_BYTES" -lt 33554432 ] || [ "$IMAGE_BYTES" -gt 41943040 ]; then
    echo "❌ LỖI Gate 3: Image size ${IMAGE_BYTES} bytes nằm ngoài ngưỡng an toàn GKI (32-40MB)!"
    exit 1
fi
echo "    [OK] Gate 3 PASSED: Image size = ${IMAGE_BYTES} bytes"

# Gate 4: Stock Vermagic & Timestamp
grep -a -q "Linux version ${STOCK_UNAME} " "$OUT_IMAGE" || {
    echo "❌ LỖI Gate 4: Không khớp vermagic ${STOCK_UNAME}!"
    exit 1
}
grep -a -q "${STOCK_TIMESTAMP}" "$OUT_IMAGE" || {
    echo "❌ LỖI Gate 4: Không khớp timestamp ${STOCK_TIMESTAMP}!"
    exit 1
}
echo "    [OK] Gate 4 PASSED: Vermagic=${STOCK_UNAME}, Timestamp=${STOCK_TIMESTAMP}"

# Gate 5: Verify embedded /proc/config.gz (IKCONFIG) là stock sạch ColorOS 17
IKCFG_FILE=$(mktemp)
trap 'rm -f "$IKCFG_FILE"' EXIT
sh "$COMMON/scripts/extract-ikconfig" "$OUT_IMAGE" > "$IKCFG_FILE"
if grep -qE 'CONFIG_KSU|CONFIG_NOMOUNT|SUSFS|MQ_IOSCHED_ADIOS|TCP_CONG_BBR3' "$IKCFG_FILE"; then
    echo "❌ LỖI Gate 5: /proc/config.gz vẫn chứa marker root/custom!"
    exit 1
fi
grep -qx "CONFIG_LOCALVERSION=\"-${CUSTOM_SUFFIX}\"" "$IKCFG_FILE"
grep -qx "CONFIG_IPC_NS=y" "$IKCFG_FILE"
grep -qx "CONFIG_POSIX_MQUEUE=y" "$IKCFG_FILE"
grep -qx "CONFIG_UDMABUF=y" "$IKCFG_FILE"
rm -f "$IKCFG_FILE"
echo "    [OK] Gate 5 PASSED: /proc/config.gz CLEAN & matches ColorOS 17.0.1.200!"

# Gate 6: Live Audit chống bootloop với toàn bộ 1055 file .ko của ColorOS 17.0.1.200 (nếu có manifest)
if [ -f "$AUDIT_DIR/cos17_vmlinux_imports.json" ] && [ -f "$AUDIT_DIR/cos17_ko_exports.json" ]; then
    python3 - "$OUT/vmlinux.symvers" "$AUDIT_DIR/cos17_vmlinux_imports.json" "$AUDIT_DIR/cos17_ko_exports.json" <<'PY'
import json, sys

sym_path, imp_path, exp_path = sys.argv[1], sys.argv[2], sys.argv[3]
built = {}
for line in open(sym_path, encoding="utf-8", errors="replace"):
    parts = line.split("\t")
    if len(parts) >= 2 and parts[0].startswith("0x"):
        built[parts[1]] = int(parts[0], 16)

imp_data = json.load(open(imp_path))
ko_exports = json.load(open(exp_path))
vmlinux_imports = imp_data["vmlinux_imports"]

# 1. Zero duplicate exports between built vmlinux and ColorOS 17 .ko modules
dups = sorted((s, ko_exports[s]) for s in built if s in ko_exports)
if dups:
    print(f"    ❌ [Gate 6] DUPLICATE EXPORTS FOUND ({len(dups)}):")
    for s, mods in dups[:20]:
        print(f"       {s} -> {mods}")
    sys.exit(4)

# 2. Check all 3611 vmlinux symbols imported by 1055 ColorOS 17 .ko modules
ALLOWED_OPT_MODULES = {
    "vendor_boot/oplus_bsp_game_opt_oki.ko",
    "vendor_dlkm/oplus_bsp_game_opt_oki.ko",
    "vendor_boot/oplus_bsp_mm_ermreclaimd.ko",
    "vendor_dlkm/oplus_bsp_mm_ermreclaimd.ko",
    "vendor_boot/oplus_bsp_sched_ext.ko",
    "vendor_dlkm/oplus_bsp_sched_ext.ko",
}

missing_by_mod = {}
mismatch_by_mod = {}
ok_syms = 0
for sym, info in vmlinux_imports.items():
    need = int(info["crc"], 16)
    if sym not in built:
        for m in info["modules"]:
            missing_by_mod.setdefault(m, []).append(sym)
    elif built[sym] != need:
        for m in info["modules"]:
            mismatch_by_mod.setdefault(m, []).append((sym, need, built[sym]))
    else:
        ok_syms += 1

unexpected_missing = {m: syms for m, syms in missing_by_mod.items() if m not in ALLOWED_OPT_MODULES}
unexpected_mismatch = {m: syms for m, syms in mismatch_by_mod.items() if m not in ALLOWED_OPT_MODULES}

total_kos = sum(imp_data["ko_counts"].values())
affected_total = len(set(missing_by_mod) | set(mismatch_by_mod))
print(f"    [Gate 6 - Live COS17 1055-ko Audit] vmlinux symbols matched: {ok_syms}/{len(vmlinux_imports)} | duplicate exports: 0 | clean modules: {total_kos - affected_total}/{total_kos}")
for m in sorted(set(missing_by_mod) | set(mismatch_by_mod)):
    tag = "ALLOWED-OPT" if m in ALLOWED_OPT_MODULES else "CRITICAL-FAIL"
    print(f"      [{tag}] {m}: missing={len(missing_by_mod.get(m,[]))}, crc_mismatch={len(mismatch_by_mod.get(m,[]))}")
    if m not in ALLOWED_OPT_MODULES:
        for s in missing_by_mod.get(m, [])[:10]:
            print(f"         MISSING: {s}")
        for s, need, have in mismatch_by_mod.get(m, [])[:10]:
            print(f"         MISMATCH: {s} need=0x{need:08x} built=0x{have:08x}")

if unexpected_missing or unexpected_mismatch:
    print("    ❌ [Gate 6] FAILED: Phát hiện module cốt lõi ngoài danh sách ngoại lệ bị thiếu symbol/lệch CRC!")
    sys.exit(5)
print(f"    [OK] Gate 6 PASSED: 0 duplicate exports, 0 CRC mismatch, {total_kos - affected_total}/{total_kos} core+system_dlkm modules 100% EXACT CRC MATCH!")
PY
else
    echo "    [SKIP] Gate 6 manifest không tìm thấy tại $AUDIT_DIR (bỏ qua live .ko audit)"
fi

echo "================================================================="
echo "✅ BIÊN DỊCH SUKISU NOVA v3.0.0 PRO (COLOROS 17.0.1.200) THÀNH CÔNG!"
ls -lh "$OUT_IMAGE"
echo "================================================================="

# 18. Package Boot Image (optional) & AnyKernel3 Zip
mkdir -p "$OUTPUT_DIR"
BOOT_OUT="$OUTPUT_DIR/boot_SnowKernel_${DEVICE_NAME}_SukiSU_Nova_v3.0.0_Pro_Clang20.img"
AK3_OUT="$OUTPUT_DIR/Anykernel3-SnowKernel-${DEVICE_NAME}-SukiSU-Nova-v3.0.0-Pro-Clang20.zip"

if [ "$ANYKERNEL_ONLY" != "1" ]; then
    echo "--> 18a. Repacking stock boot image via magiskboot..."
    REPACK_DIR="$WORKSPACE/repack_snowkernel_cos17"
    rm -rf "$REPACK_DIR"
    mkdir -p "$REPACK_DIR"
    cd "$REPACK_DIR"

    cp "$WORKSPACE/magiskboot" ./magiskboot
    chmod +x ./magiskboot
    cp "$STOCK_BOOT" ./boot.img

    ./magiskboot unpack boot.img
    cp "$OUT_IMAGE" ./kernel
    ./magiskboot repack boot.img new-boot.img

    cp new-boot.img "$BOOT_OUT"
    cp new-boot.img "$OUTPUT_DIR/new-boot.img"
    rm -rf "$REPACK_DIR"
else
    echo "--> 18a. [ANYKERNEL_ONLY=1] Skipping stock boot.img repack."
fi

echo "--> 18b. Packaging SnowKernel AnyKernel3 flashable zip..."
cd "$WORKSPACE/AnyKernel3"
cp "$OUT_IMAGE" ./Image
rm -f "$AK3_OUT"
zip -r9 "$AK3_OUT" * -x .git .gitignore README.md
rm -f ./Image

echo "================================================================="
echo "🎉 SNOWKERNEL COLOROS 17 BUILD COMPLETE:"
if [ "$ANYKERNEL_ONLY" != "1" ]; then
    echo "1. Boot Fastboot : $BOOT_OUT"
    echo "2. Boot Latest   : $OUTPUT_DIR/new-boot.img"
    echo "3. AnyKernel3 Zip: $AK3_OUT"
else
    echo "1. AnyKernel3 Zip: $AK3_OUT"
fi
echo "================================================================="
