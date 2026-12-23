#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# SnowKernel — Oplus Flagship Suite (SM8650 · SM8750 · SM8850) Linux Env Setup
# Target OS : Ubuntu 24.04/26.04, Debian 12/13, Arch/CachyOS/Manjaro (x86_64)
# Supports  : SM8650 (6.1.157 Clang 20) | SM8750 (6.6 Clang 18) | SM8850 (6.12 Clang 19 + Rust)
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
WORKSPACE="${WORKSPACE:-$HOME/kernel_workspace}"
WORKSPACE="$(realpath -m "$WORKSPACE")"
COMMON="$WORKSPACE/kernel_platform/common"
TARGET_SOC="${TARGET_SOC:-all}" # sm8650 | sm8750 | sm8850 | all

KERNEL_REPO_SM8650="https://github.com/OnePlusOSS/android_kernel_common_oneplus_sm8650.git"
KERNEL_BRANCH_SM8650="oneplus/sm8650_b_16.0.0_oneplus_13r"
KERNEL_COMMIT_SM8650="7a7ae28e849b0f9b42b8b6fc26feebe1864bf7ac"

SKIP_PKG="${SKIP_PKG:-${SKIP_APT:-0}}"
SKIP_UDEV="${SKIP_UDEV:-0}"
SKIP_CLONE="${SKIP_CLONE:-0}"
CCACHE_MAX_SIZE="${CCACHE_MAX_SIZE:-12G}"

echo "================================================================="
echo "❄️  SNOWKERNEL — OPLUS FLAGSHIP SUITE LINUX ENV SETUP"
echo "   Repo Root  : $REPO_ROOT"
echo "   Workspace  : $WORKSPACE"
echo "   Target SoC : $TARGET_SOC (SM8650 · SM8750 · SM8850)"
echo "================================================================="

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

# Case-sensitive filesystem check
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

# Install host packages + Clang 20 (SM8750 Clang 18 & SM8850 Clang 19+Rust are auto-fetched by their build scripts)
if [ "$SKIP_PKG" != "1" ]; then
    if [ "$DISTRO_FAMILY" = "debian" ]; then
        echo "--> 1. Installing host dependencies (APT)..."
        sudo apt-get update
        sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
            ca-certificates curl wget aria2 gnupg lsb-release \
            git python3 build-essential bc bison flex \
            libssl-dev libelf-dev libdw-dev dwarves \
            gcc-aarch64-linux-gnu binutils-aarch64-linux-gnu \
            zip unzip ccache patch zstd libncurses-dev xz-utils kmod cpio

        if apt-cache show android-sdk-platform-tools >/dev/null 2>&1; then
            sudo DEBIAN_FRONTEND=noninteractive apt-get install -y android-sdk-platform-tools || true
        fi

        if [ "$TARGET_SOC" = "all" ] || [ "$TARGET_SOC" = "sm8650" ]; then
            echo "--> 2. Installing LLVM / Clang 20 + LLD 20 (for SM8650 6.1.157)..."
            if [ -x /usr/lib/llvm-20/bin/clang ] && [ -x /usr/lib/llvm-20/bin/ld.lld ]; then
                echo "    [OK] Clang 20 already installed at /usr/lib/llvm-20/bin"
            elif apt-cache show clang-20 >/dev/null 2>&1 && apt-cache show lld-20 >/dev/null 2>&1; then
                sudo DEBIAN_FRONTEND=noninteractive apt-get install -y clang-20 lld-20 llvm-20
            else
                CODENAME="${UBUNTU_CODENAME:-${VERSION_CODENAME:-$(lsb_release -cs)}}"
                sudo install -d -m 0755 /usr/share/keyrings
                curl -fsSL https://apt.llvm.org/llvm-snapshot.gpg.key \
                    | sudo gpg --dearmor --yes -o /usr/share/keyrings/llvm-archive-keyring.gpg
                echo "deb [signed-by=/usr/share/keyrings/llvm-archive-keyring.gpg] http://apt.llvm.org/${CODENAME}/ llvm-toolchain-${CODENAME}-20 main" \
                    | sudo tee /etc/apt/sources.list.d/llvm-20.list >/dev/null
                sudo apt-get update
                sudo DEBIAN_FRONTEND=noninteractive apt-get install -y clang-20 lld-20 llvm-20
            fi
        fi
    elif [ "$DISTRO_FAMILY" = "arch" ]; then
        echo "--> 1. Installing host dependencies & Clang 20 (pacman)..."
        sudo pacman -Sy --needed --noconfirm \
            base-devel git python bc bison flex openssl libelf pahole \
            aarch64-linux-gnu-gcc aarch64-linux-gnu-binutils \
            zip unzip ccache patch zstd ncurses xz kmod cpio curl wget aria2 \
            android-tools clang20 lld20 llvm20
    else
        echo "⚠️  Unsupported distro '${ID:-unknown}' for auto package install."
        echo "   Install build tools manually, then re-run with SKIP_PKG=1."
        exit 1
    fi
else
    echo "--> [SKIP_PKG=1] Skipping host package installation."
fi

# USB udev rules for Oplus (OPPO / OnePlus / Realme) & Qualcomm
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

# Stage SnowKernel assets for all 3 SoCs into WORKSPACE
echo "--> 4. Staging SnowKernel build scripts & patches into $WORKSPACE..."
mkdir -p "$WORKSPACE/kernel_platform" "$WORKSPACE/stock" "$WORKSPACE/patches" \
         "$WORKSPACE/output_cos17" "$WORKSPACE/output_sm8750" "$WORKSPACE/output_sm8850"

if [ -d "$REPO_ROOT/patches/cctv18_patches" ]; then
    rm -rf "$WORKSPACE/cctv18_patches"
    cp -a "$REPO_ROOT/patches/cctv18_patches" "$WORKSPACE/cctv18_patches"
fi
for soc_p in sm8750 sm8850; do
    if [ -d "$REPO_ROOT/patches/$soc_p" ]; then
        rm -rf "$WORKSPACE/patches/$soc_p"
        cp -a "$REPO_ROOT/patches/$soc_p" "$WORKSPACE/patches/$soc_p"
    fi
done

if [ -d "$REPO_ROOT/AnyKernel3" ]; then
    rm -rf "$WORKSPACE/AnyKernel3"
    cp -a "$REPO_ROOT/AnyKernel3" "$WORKSPACE/AnyKernel3"
fi

if [ -f "$REPO_ROOT/tools/magiskboot" ]; then
    install -m 0755 "$REPO_ROOT/tools/magiskboot" "$WORKSPACE/magiskboot"
fi

for sc in build_snowkernel_cos17.sh build_snowkernel_sm8750.sh build_snowkernel_sm8850.sh; do
    if [ -f "$REPO_ROOT/scripts/$sc" ]; then
        install -m 0755 "$REPO_ROOT/scripts/$sc" "$WORKSPACE/$sc"
        sed -i 's/\r$//' "$WORKSPACE/$sc"
        echo "    [OK] Staged $WORKSPACE/$sc"
    fi
done

# Clone shared patch repos & SM8650 base tree
if [ "$SKIP_CLONE" != "1" ]; then
    echo "--> 5. Cloning shared patch repositories..."
    if [ ! -d "$WORKSPACE/bouteille_patches/.git" ]; then
        git clone --depth 5 https://github.com/Bouteillepleine/kernel_patches.git "$WORKSPACE/bouteille_patches"
    fi
    if [ "$TARGET_SOC" = "all" ] || [ "$TARGET_SOC" = "sm8650" ]; then
        if [ ! -d "$WORKSPACE/susfs4oki/.git" ]; then
            git clone --branch oki-android14-6.1 https://github.com/cctv18/susfs4oki.git "$WORKSPACE/susfs4oki"
        fi
        if [ -d "$COMMON/.git" ] && git -C "$COMMON" cat-file -e "${KERNEL_COMMIT_SM8650}^{commit}" 2>/dev/null; then
            echo "    [OK] SM8650 kernel tree already has ${KERNEL_COMMIT_SM8650:0:12}"
        else
            rm -rf "$COMMON"
            git clone --branch "$KERNEL_BRANCH_SM8650" --single-branch --depth 10 "$KERNEL_REPO_SM8650" "$COMMON"
            git -C "$COMMON" checkout --detach "$KERNEL_COMMIT_SM8650"
        fi
    fi
else
    echo "--> [SKIP_CLONE=1] Skipping Git repository cloning."
fi

if command -v ccache >/dev/null 2>&1; then
    ccache -M "$CCACHE_MAX_SIZE" >/dev/null
fi

echo "================================================================="
echo "🎉 SNOWKERNEL OPLUS MULTI-SOC ENVIRONMENT READY!"
echo "   Workspace : $WORKSPACE"
echo ""
echo "👉 1. Snapdragon 8 Gen 3 (SM8650 · GKI 6.1.157 · Clang 20):"
echo "      ANYKERNEL_ONLY=1 bash \"$WORKSPACE/build_snowkernel_cos17.sh\""
echo ""
echo "👉 2. Snapdragon 8 Elite (SM8750 · GKI 6.6.118 / 6.6.89 · AOSP Clang 18):"
echo "      KERNEL_SUBLEVEL=118 bash \"$WORKSPACE/build_snowkernel_sm8750.sh\""
echo "      KERNEL_SUBLEVEL=89  bash \"$WORKSPACE/build_snowkernel_sm8750.sh\""
echo ""
echo "👉 3. Snapdragon 8 Elite Gen 5 (SM8850 · GKI 6.12.58 / 6.12.38 / 6.12.23 · Clang 19 + Rust):"
echo "      KERNEL_SUBLEVEL=58 bash \"$WORKSPACE/build_snowkernel_sm8850.sh\""
echo "      KERNEL_SUBLEVEL=38 bash \"$WORKSPACE/build_snowkernel_sm8850.sh\""
echo "      KERNEL_SUBLEVEL=23 bash \"$WORKSPACE/build_snowkernel_sm8850.sh\""
echo "================================================================="
