#
# Copyright (C) 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
# Pantech MSM8974 phones on mainline Linux 7.x: board configuration shared by the device trees

COMMON_PATH := device/pantech/msm8974-common

# Architecture (MSM8974, Krait, 32-bit only)
TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv7-a-neon
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi
TARGET_CPU_VARIANT := krait
TARGET_CPU_VARIANT_RUNTIME := krait

TARGET_BOARD_PLATFORM := msm8974
TARGET_BOOTLOADER_BOARD_NAME := MSM8974
TARGET_NO_BOOTLOADER := true

BUILD_BROKEN_DUP_RULES := true
BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES := true

# Boot image layout of the Pantech LK
BOARD_KERNEL_BASE := 0x00000000
BOARD_KERNEL_PAGESIZE := 2048
BOARD_KERNEL_IMAGE_NAME := zImage
# Layout of the verified release images (scripts/mk_diag_boot.sh): the size-reduced kernel ends
# at ~16 MB and the relocated zImage below 0x01e00000 (checked at every kernel build by
# scripts/kbuild_small.sh), so the DT goes to 0x01e00000 and the ramdisk to 0x02000000.
BOARD_MKBOOTIMG_ARGS := --kernel_offset 0x00008000 --ramdisk_offset 0x02000000 --tags_offset 0x01e00000

# The LK (CAF) takes the device tree from a QCDT block (dt_size in the boot header). AOSP mkbootimg
# cannot write that, so mkbootimg.mk builds the image and converts it with tools/mkqcdtboot.py.
# The device names the kernel (TARGET_PREBUILT_KERNEL) and the dt.img (BOARD_QCDT_IMAGE).
BOARD_CUSTOM_BOOTIMG_MK := $(COMMON_PATH)/mkbootimg.mk
BOARD_CUSTOM_BOOTIMG := true

# Graphics: Adreno 330 via DRM/MSM + Mesa freedreno + minigbm + drm_hwcomposer
BOARD_GPU_DRIVERS := freedreno
BOARD_MESA3D_USES_MESON_BUILD := true
# softpipe: CPU fallback while the Adreno 330 has no IOMMU on Linux 7 (no msm8974 GPU SMMU support
# upstream); selected with vendor.mesa.android.no.kms.swrast=true (device.mk). No LLVM on Android.
BOARD_MESA3D_GALLIUM_DRIVERS := freedreno softpipe
BOARD_MESA3D_FORCE_SOFTPIPE := true
BOARD_MESA3D_BUILD_LIBGBM := true

# /metadata mount point (aconfigd flag storage, apexd, odsign, PackageWatchdog). There is no metadata
# partition in the stock layout, so init.msm8974.metadata.rc bind-mounts /cache/metadata there.
BOARD_USES_METADATA_PARTITION := true

# /firmware: mount point for the stock modem (vfat) partition holding the ADSP/WCNSS/modem
# images; /vendor/firmware/* symlinks point into it (firmware/Android.bp)
BOARD_ROOT_EXTRA_FOLDERS := firmware

# /vendor is a directory of the system partition on these phones
TARGET_COPY_OUT_VENDOR := system/vendor
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true

# Recovery
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888

# Properties
TARGET_SYSTEM_PROP += $(COMMON_PATH)/system.prop
TARGET_VENDOR_PROP += $(COMMON_PATH)/vendor.prop

# VINTF: mainline kernel lacks ACK-only configs (ASHMEM, QUOTA2, ...)
DEVICE_MANIFEST_FILE := $(COMMON_PATH)/manifest.xml
DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE += $(COMMON_PATH)/framework_compatibility_matrix.xml

DEVICE_MATRIX_FILE := $(COMMON_PATH)/compatibility_matrix.xml

# Wi-Fi (wcn36xx, nl80211, no vendor HAL)
BOARD_HOSTAPD_DRIVER := NL80211
BOARD_WPA_SUPPLICANT_DRIVER := NL80211
# Driver commands of the Wi-Fi service (setCountryCode -> COUNTRY xx): without a private
# library wpa_supplicant has no handler and every command fails (wpa_supplicant_8_lib/).
BOARD_WPA_SUPPLICANT_PRIVATE_LIB := lib_driver_cmd_ef60
WPA_SUPPLICANT_VERSION := VER_0_8_X
# install the AIDL supplicant init service (otherwise servicemanager retries it forever)
WIFI_HIDL_UNIFIED_SUPPLICANT_SERVICE_RC_ENTRY := true

# SELinux
BOARD_VENDOR_SEPOLICY_DIRS += $(COMMON_PATH)/sepolicy/vendor
# Platform rules for code paths that only 32-bit builds take
SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += $(COMMON_PATH)/sepolicy/private

# Non-A/B device; Android 16 defaults AB_OTA_UPDATER to true
AB_OTA_UPDATER := false

# Security patch (vendor = this build)
VENDOR_SECURITY_PATCH := $(PLATFORM_SECURITY_PATCH)
