#
# Copyright (C) 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
# Boot / recovery images for the Pantech (CAF) LK: an AOSP header-v0 image with the QCDT
# device-tree block appended and its size stored in the CAF dt_size header slot. AOSP mkbootimg
# can no longer do that, so the image is built without the DT and then converted by
# tools/mkqcdtboot.py. The kernel (TARGET_PREBUILT_KERNEL) and the
# dt.img (BOARD_QCDT_IMAGE) are named by the BoardConfig.mk of the device.

QCDT_TOOL := device/pantech/msm8974-common/tools/mkqcdtboot.py
QCDT_DT_IMAGE := $(BOARD_QCDT_IMAGE)

# The kernel must be a prerequisite: INTERNAL_BOOTIMAGE_FILES does not name it. Without it the
# image could be packed before the new prebuilt kernel was copied to $(PRODUCT_OUT)/kernel
# (2026-12-03: boot.img 15:40:54.87 with the previous kernel, kernel copied 15:40:55.08).
$(INSTALLED_BOOTIMAGE_TARGET): $(MKBOOTIMG) $(call bootimage-to-kernel,$(INSTALLED_BOOTIMAGE_TARGET)) $(INTERNAL_BOOTIMAGE_FILES) $(QCDT_DT_IMAGE) $(QCDT_TOOL)
	$(call pretty,"Target boot image (QCDT): $@")
	$(MKBOOTIMG) --kernel $(call bootimage-to-kernel,$@) $(INTERNAL_BOOTIMAGE_ARGS) $(INTERNAL_MKBOOTIMG_VERSION_ARGS) $(BOARD_MKBOOTIMG_ARGS) --output $@.nodt
	prebuilts/build-tools/path/linux-x86/python3 $(QCDT_TOOL) $@.nodt $(QCDT_DT_IMAGE) $@
	rm -f $@.nodt
	$(call assert-max-image-size,$@,$(BOARD_BOOTIMAGE_PARTITION_SIZE))

$(INSTALLED_RECOVERYIMAGE_TARGET): $(MKBOOTIMG) $(recoveryimage-deps) $(QCDT_DT_IMAGE) $(QCDT_TOOL)
	$(call pretty,"Target recovery image (QCDT): $@")
	$(MKBOOTIMG) $(INTERNAL_RECOVERYIMAGE_ARGS) $(INTERNAL_MKBOOTIMG_VERSION_ARGS) $(BOARD_MKBOOTIMG_ARGS) --output $@.nodt
	prebuilts/build-tools/path/linux-x86/python3 $(QCDT_TOOL) $@.nodt $(QCDT_DT_IMAGE) $@
	rm -f $@.nodt
	$(call assert-max-image-size,$@,$(BOARD_RECOVERYIMAGE_PARTITION_SIZE))
