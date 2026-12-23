### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers | SnowKernel Oplus ColorOS 17 Edition (credits: cctv18)

### AnyKernel setup
# global properties
properties() { '
kernel.string=SnowKernel — Oplus ColorOS 17 Edition (GKI 6.1.157)
do.devicecheck=0
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=
device.name2=
device.name3=
device.name4=
device.name5=
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties

### AnyKernel install
## boot shell variables
BLOCK=boot
IS_SLOT_DEVICE=auto
RAMDISK_COMPRESSION=auto
PATCH_VBMETA_FLAG=auto
NO_MAGISK_CHECK=1

# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh

ui_print "========================================="
ui_print " ❄️  SnowKernel — Oplus ColorOS 17"
ui_print "     GKI 6.1.157 · SukiSU-Nova v3.0.0"
ui_print "     NoMount Prism + SuSFS v2.4.0 Pro"
ui_print "========================================="

# Resolving occasional file system I/O latency issues which may cause binary execution exceptions
sync
sleep 0.5
chmod -R 755 $AKHOME/tools

# boot install
split_boot
if [ -f "split_img/ramdisk.cpio" ]; then
    unpack_ramdisk
    write_boot
else
    flash_boot
fi
## end boot install

# Optional companion module auto-install when bundled in zip
if [ -f "$AKHOME/zram.zip" ]; then
    MODULE_PATH="$AKHOME/zram.zip"
    KSUD_PATH="/data/adb/ksud"
    if [ -f "$KSUD_PATH" ]; then
        ui_print "Installing zRAM companion module..."
        /data/adb/ksud module install "$MODULE_PATH"
        ui_print "zRAM module installation complete!"
    else
        ui_print "ksud not found, skipping zRAM module installation."
    fi
fi
if [ -f "$AKHOME/kpn.zip" ]; then
    MODULE_PATH="$AKHOME/kpn.zip"
    KSUD_PATH="/data/adb/ksud"
    if [ -f "$KSUD_PATH" ]; then
        ui_print "Installing KP-N companion module..."
        /data/adb/ksud module install "$MODULE_PATH"
        ui_print "KP-N module installation complete!"
    else
        ui_print "ksud not found, skipping KP-N module installation."
    fi
fi
