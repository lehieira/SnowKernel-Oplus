#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# SnowKernel — Oplus ColorOS 17 Edition (GKI 6.1.157) - Linux Build Env Setup
# Target OS : Ubuntu 24.04/26.04, Debian 12/13, Arch/CachyOS/Manjaro (x86_64)
# Toolchain : LLVM / Clang 20 + LLD 20
# Base Tree : OnePlusOSS/android_kernel_common_oneplus_sm8650 (Linux 6.1.157)
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
WORKSPACE="${WORKSPACE:-$HOME/kernel_workspace}"
WORKSPACE="$(realpath -m "$WORKSPACE")"
COMMON="$WORKSPACE/kernel_platform/common"
KERNEL_REPO="https://github.com/OnePlusOSS/android_kernel_common_oneplus_sm8650.git"
KERNEL_BRANCH="oneplus/sm8650_b_16.0.0_oneplus_13r"
KERNEL_COMMIT="7a7ae28e849b0f9b42b8b6fc26feebe1864bf7ac"
SKIP_PKG="${SKIP_PKG:-${SKIP_APT:-0}}"
SKIP_UDEV="${SKIP_UDEV:-0}"
SKIP_CLONE="${SKIP_CLONE:-0}"
CCACHE_MAX_SIZE="${CCACHE_MAX_SIZE:-8G}"

echo "================================================================="
echo "❄️  SNOWKERNEL — OPLUS COLOROS 17 (GKI 6.1.157) ENV SETUP"
echo "   Repo Root  : $REPO_ROOT"
echo "   Workspace  : $WORKSPACE"
echo "   Kernel Repo: $KERNEL_REPO"
echo "   Branch/Pin : $KERNEL_BRANCH @ ${KERNEL_COMMIT:0:12}"
echo "================================================================="

# 1. User & Architecture checks
if [ "$(id -u)" -eq 0 ]; then
    echo "❌ Do not run this script directly as root (sudo bash ...)."
    echo "   Run as a normal user: bash scripts/setup_linux_env.sh"
    exit 1
fi

ARCH_HOST="$(uname -m)"
if [ "$ARCH_HOST" != "x86_64" ]; then
    echo "❌ Unsupported host architecture '$ARCH_HOST' (requires x86_64)."
    exit 1
fi

if [ ! -r /etc/os-release ]; then
    echo "❌ Cannot read /etc/os-release."
    exit 1
fi
# shellcheck disable=SC1091
. /etc/os-release
echo "--> OS detected: ${PRETTY_NAME:-Unknown} (${ARCH_HOST})"

DISTRO_FAMILY="unknown"
case "${ID:-}" in
    ubuntu|debian|linuxmint|pop|neon|zorin|elementary) DISTRO_FAMILY="debian" ;;
    arch|cachyos|endeavouros|manjaro|garuda) DISTRO_FAMILY="arch" ;;
    *)
        if [[ "${ID_LIKE:-}" == *debian* || "${ID_LIKE:-}" == *ubuntu* ]]; then
            DISTRO_FAMILY="debian"
        elif [[ "${ID_LIKE:-}" == *arch* ]]; then
            DISTRO_FAMILY="arch"
        fi
        ;;
esac

# 2. Case-sensitive filesystem check
mkdir -p "$WORKSPACE"
CASE_TMP="$(mktemp -d "$WORKSPACE/.casecheck.XXXXXX")"
touch "$CASE_TMP/testfile"
if [ -e "$CASE_TMP/TESTFILE" ]; then
    rm -rf "$CASE_TMP"
    echo "❌ FILESYSTEM ERROR: $WORKSPACE is on a case-insensitive filesystem (NTFS/FAT32)."
    echo "   Use a native Linux filesystem (ext4 / btrfs / xfs), e.g.:"
    echo "   WORKSPACE=\$HOME/kernel_workspace bash scripts/setup_linux_env.sh"
    exit 1
fi
rm -rf "$CASE_TMP"
echo "    [OK] Case-sensitive Linux filesystem verified at $WORKSPACE"

# 3. Install host build dependencies + LLVM/Clang 20 + LLD 20
if [ "$SKIP_PKG" != "1" ]; then
    if [ "$DISTRO_FAMILY" = "debian" ]; then
        echo "--> 1. Installing kernel host dependencies (APT)..."
        sudo apt-get update
        sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
            ca-certificates curl wget gnupg lsb-release \
            git python3 build-essential bc bison flex \
            libssl-dev libelf-dev dwarves \
            gcc-aarch64-linux-gnu binutils-aarch64-linux-gnu \
            zip unzip ccache patch zstd libncurses-dev xz-utils kmod cpio

        if apt-cache show android-sdk-platform-tools >/dev/null 2>&1; then
            sudo DEBIAN_FRONTEND=noninteractive apt-get install -y android-sdk-platform-tools || true
        fi

        echo "--> 2. Installing LLVM / Clang 20 + LLD 20..."
        if [ -x /usr/lib/llvm-20/bin/clang ] && [ -x /usr/lib/llvm-20/bin/ld.lld ]; then
            echo "    [OK] Clang 20 already installed at /usr/lib/llvm-20/bin"
        elif apt-cache show clang-20 >/dev/null 2>&1 && apt-cache show lld-20 >/dev/null 2>&1; then
            sudo DEBIAN_FRONTEND=noninteractive apt-get install -y clang-20 lld-20 llvm-20
        else
            CODENAME="${UBUNTU_CODENAME:-${VERSION_CODENAME:-$(lsb_release -cs)}}"
            echo "    Adding official apt.llvm.org repository for '${CODENAME}'..."
            sudo install -d -m 0755 /usr/share/keyrings
            curl -fsSL https://apt.llvm.org/llvm-snapshot.gpg.key \
                | sudo gpg --dearmor --yes -o /usr/share/keyrings/llvm-archive-keyring.gpg
            echo "deb [signed-by=/usr/share/keyrings/llvm-archive-keyring.gpg] http://apt.llvm.org/${CODENAME}/ llvm-toolchain-${CODENAME}-20 main" \
                | sudo tee /etc/apt/sources.list.d/llvm-20.list >/dev/null
            sudo apt-get update
            sudo DEBIAN_FRONTEND=noninteractive apt-get install -y clang-20 lld-20 llvm-20
        fi
    elif [ "$DISTRO_FAMILY" = "arch" ]; then
        echo "--> 1. Installing kernel host dependencies & Clang 20 (pacman)..."
        sudo pacman -Sy --needed --noconfirm \
            base-devel git python bc bison flex openssl libelf pahole \
            aarch64-linux-gnu-gcc aarch64-linux-gnu-binutils \
            zip unzip ccache patch zstd ncurses xz kmod cpio curl wget \
            android-tools clang20 lld20 llvm20
    else
        echo "⚠️  Unsupported distro '${ID:-unknown}' for auto package install."
        echo "   Install Clang 20 / LLD 20 + kernel build tools manually, then run with SKIP_PKG=1."
        exit 1
    fi
else
    echo "--> [SKIP_PKG=1] Skipping host package installation."
fi

# Detect Clang 20 toolchain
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

DETECTED_LLVM="$(detect_llvm20_bin || true)"
if [ -z "$DETECTED_LLVM" ]; then
    echo "❌ ERROR: Clang 20 + LLD 20 not found! Set LLVM_BIN or install LLVM 20."
    exit 1
fi
echo "    [OK] Toolchain: $("$DETECTED_LLVM/clang" --version | head -n 1) ($DETECTED_LLVM)"

# 4. USB udev rules for Oplus (OPPO / OnePlus / Realme) & Qualcomm
if [ "$SKIP_UDEV" != "1" ] && [ -d /etc/udev/rules.d ]; then
    echo "--> 3. Installing USB udev rules for Oplus (OPPO / OnePlus / Realme) & Qualcomm..."
    sudo tee /etc/udev/rules.d/51-android-oplus.rules >/dev/null <<'EOF'
# Oplus (OPPO / OnePlus / Realme: 22d9, OnePlus: 2a70), Google Fastboot (18d1), Qualcomm (05c6)
SUBSYSTEM=="usb", ATTR{idVendor}=="22d9", MODE="0666", TAG+="uaccess"
SUBSYSTEM=="usb", ATTR{idVendor}=="2a70", MODE="0666", TAG+="uaccess"
SUBSYSTEM=="usb", ATTR{idVendor}=="18d1", MODE="0666", TAG+="uaccess"
SUBSYSTEM=="usb", ATTR{idVendor}=="05c6", MODE="0666", TAG+="uaccess"
EOF
    sudo udevadm control --reload-rules >/dev/null 2>&1 || true
    sudo udevadm trigger >/dev/null 2>&1 || true
    echo "    [OK] Installed /etc/udev/rules.d/51-android-oplus.rules"
fi

# 5. Stage SnowKernel assets into WORKSPACE
echo "--> 4. Staging SnowKernel build assets into $WORKSPACE..."
mkdir -p "$WORKSPACE/kernel_platform" "$WORKSPACE/stock" "$WORKSPACE/output_cos17"

if [ -d "$REPO_ROOT/patches/cctv18_patches" ]; then
    rm -rf "$WORKSPACE/cctv18_patches"
    cp -a "$REPO_ROOT/patches/cctv18_patches" "$WORKSPACE/cctv18_patches"
    echo "    [OK] Staged $WORKSPACE/cctv18_patches"
fi

if [ -d "$REPO_ROOT/AnyKernel3" ]; then
    rm -rf "$WORKSPACE/AnyKernel3"
    cp -a "$REPO_ROOT/AnyKernel3" "$WORKSPACE/AnyKernel3"
    echo "    [OK] Staged $WORKSPACE/AnyKernel3"
fi

if [ -f "$REPO_ROOT/tools/magiskboot" ]; then
    install -m 0755 "$REPO_ROOT/tools/magiskboot" "$WORKSPACE/magiskboot"
    echo "    [OK] Staged $WORKSPACE/magiskboot"
fi

if [ -f "$REPO_ROOT/scripts/build_snowkernel_cos17.sh" ]; then
    install -m 0755 "$REPO_ROOT/scripts/build_snowkernel_cos17.sh" "$WORKSPACE/build_snowkernel_cos17.sh"
    sed -i 's/\r$//' "$WORKSPACE/build_snowkernel_cos17.sh"
    echo "    [OK] Staged $WORKSPACE/build_snowkernel_cos17.sh"
fi

# 6. Clone patch repositories & OnePlusOSS SM8650 6.1.157 kernel source
if [ "$SKIP_CLONE" != "1" ]; then
    echo "--> 5. Cloning patch repositories (susfs4oki & bouteille_patches)..."
    if [ ! -d "$WORKSPACE/susfs4oki/.git" ]; then
        git clone --branch oki-android14-6.1 https://github.com/cctv18/susfs4oki.git "$WORKSPACE/susfs4oki"
    fi
    if [ ! -d "$WORKSPACE/bouteille_patches/.git" ]; then
        git clone --depth 5 https://github.com/Bouteillepleine/kernel_patches.git "$WORKSPACE/bouteille_patches"
    fi

    echo "--> 6. Cloning OnePlusOSS SM8650 6.1.157 kernel tree into $COMMON..."
    if [ -d "$COMMON/.git" ] && git -C "$COMMON" cat-file -e "${KERNEL_COMMIT}^{commit}" 2>/dev/null; then
        echo "    [OK] Kernel tree already contains commit ${KERNEL_COMMIT:0:12}"
    else
        if [ -d "$COMMON/.git" ]; then
            git -C "$COMMON" fetch --depth=5 origin "$KERNEL_BRANCH" || true
        else
            rm -rf "$COMMON"
            git clone --branch "$KERNEL_BRANCH" --single-branch --depth 10 "$KERNEL_REPO" "$COMMON"
        fi
        if ! git -C "$COMMON" cat-file -e "${KERNEL_COMMIT}^{commit}" 2>/dev/null; then
            git -C "$COMMON" fetch --depth 1 origin "$KERNEL_COMMIT" \
                || git -C "$COMMON" fetch --unshallow origin "$KERNEL_BRANCH"
        fi
    fi
    git -C "$COMMON" checkout --detach "$KERNEL_COMMIT"
    echo "    [OK] Kernel common pinned at $(git -C "$COMMON" rev-parse --short HEAD)"
else
    echo "--> [SKIP_CLONE=1] Skipping Git repository cloning."
fi

# 7. Configure ccache
if command -v ccache >/dev/null 2>&1; then
    ccache -M "$CCACHE_MAX_SIZE" >/dev/null
    echo "--> 7. Configured ccache (${CCACHE_MAX_SIZE}) at ${CCACHE_DIR:-$HOME/.cache/ccache}"
fi

# 8. Final Verification
echo "--> 8. Verifying workspace readiness..."
MISSING=0
for tool in aarch64-linux-gnu-gcc pahole python3 patch git curl zip bc bison flex ccache; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "    ❌ Missing host tool: $tool"
        MISSING=1
    fi
done
for req in \
    "$WORKSPACE/build_snowkernel_cos17.sh" \
    "$WORKSPACE/cctv18_patches/zram_patch/lz4armv8.S" \
    "$WORKSPACE/AnyKernel3/anykernel.sh" \
    "$WORKSPACE/magiskboot"
do
    if [ ! -e "$req" ]; then
        echo "    ❌ Missing asset: $req"
        MISSING=1
    fi
done
if [ "$SKIP_CLONE" != "1" ] && ! git -C "$COMMON" cat-file -e "${KERNEL_COMMIT}^{commit}" 2>/dev/null; then
    echo "    ❌ Missing kernel commit ${KERNEL_COMMIT:0:12} at $COMMON"
    MISSING=1
fi

if [ "$MISSING" -ne 0 ]; then
    echo "❌ Environment setup incomplete. See missing items above."
    exit 1
fi

echo "================================================================="
echo "🎉 SNOWKERNEL COLOROS 17 BUILD ENVIRONMENT READY!"
echo "   Workspace : $WORKSPACE"
echo "   Output Dir: $WORKSPACE/output_cos17"
echo "   Toolchain : $DETECTED_LLVM"
echo ""
echo "👉 Option A — Build Universal Oplus AnyKernel3 .zip (no stock boot.img needed):"
echo "   ANYKERNEL_ONLY=1 bash \"$WORKSPACE/build_snowkernel_cos17.sh\""
echo ""
echo "👉 Option B — Build Fastboot boot.img + AnyKernel3 .zip (device-specific):"
echo "   Copy stock boot.img to: $WORKSPACE/stock/boot_stock_cos17.img"
echo "   bash \"$WORKSPACE/build_snowkernel_cos17.sh\""
echo "================================================================="
