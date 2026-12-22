#
# Copyright (C) 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
# Pantech MSM8974 phones — mainline Linux 7.x userspace, shared by the device trees
# Structure follows sky-vega-dev-team/android_device_pantech_ef71 (lineage-21.0-7.3)

LOCAL_PATH := device/pantech/msm8974-common

# Shared storage: FUSE without sdcardfs. emulated_storage.mk is NOT inherited: it enables project-id
# quota and casefold for /data/media, and the existing userdata filesystem (ext4, must be kept, no
# reformat) has neither feature - vold then cannot create /sdcard/Android/data/<pkg> and apps get a
# null external files dir (seen with Recorder, 11-28).
PRODUCT_VENDOR_PROPERTIES += \
    external_storage.projid.enabled=0 \
    external_storage.casefold.enabled=0 \
    external_storage.sdcardfs.enabled=0

PRODUCT_SHIPPING_API_LEVEL := 19
# Mainline kernel lacks ACK-only configs (ASHMEM, QUOTA2, UID_SYS_STATS, ...)
PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := false

# MSM8974 is ARMv7-only: let NetBpfLoad run on the pure arm32 Linux 7 kernel (see NetBpfLoad.cpp patch)
PRODUCT_VENDOR_PROPERTIES += \
    ro.ef60.bpf_allow_arm32=true

# bring-up: larger log buffers so early boot logs survive until adb collects them
PRODUCT_VENDOR_PROPERTIES += \
    ro.logd.size=4M

# No GPU yet (Adreno 330 needs an IOMMU that Linux 7 cannot drive on msm8974): Mesa kms_swrast
# (softpipe, CPU) on the msm primary node, which can import gralloc dma-bufs as EGLImages
# (pure swrast cannot: SurfaceFlinger aborts "Failed to create a valid texture").
# = LIBGL_ALWAYS_SOFTWARE; needs the external/mesa platform_android.c msm patch. Remove once freedreno works.
PRODUCT_VENDOR_PROPERTIES += \
    vendor.mesa.libgl.always.software=true

# Adreno 330 (freedreno) is used when persist.vendor.ef60.gpu=1: ef60-gpu-gate.sh flips the
# property above to false before SurfaceFlinger starts, and falls back to softpipe for good if a
# GPU boot ever fails to complete (set persist.vendor.ef60.gpu=1 again to retry).
PRODUCT_VENDOR_PROPERTIES += \
    persist.vendor.ef60.gpu=1

PRODUCT_SYSTEM_PROPERTIES += \
    ro.config.avoid_gfx_accel=false

# Permissions
# No android.hardware.wifi.direct: mainline wcn36xx has no P2P interface types (iw phy: IBSS,
# managed, AP, AP/VLAN, monitor), so Wi-Fi Direct cannot work; the feature is not declared.
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.bluetooth.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth.xml \
    frameworks/native/data/etc/android.hardware.bluetooth_le.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth_le.xml \
    frameworks/native/data/etc/android.hardware.touchscreen.multitouch.jazzhand.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.touchscreen.multitouch.jazzhand.xml \
    frameworks/native/data/etc/android.hardware.usb.accessory.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.usb.accessory.xml \
    frameworks/native/data/etc/android.hardware.usb.host.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.usb.host.xml \
    frameworks/native/data/etc/android.hardware.wifi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.xml \
    frameworks/native/data/etc/android.software.midi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.midi.xml \
    frameworks/native/data/etc/android.software.ipsec_tunnels.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.ipsec_tunnels.xml

# ---- Graphics: DRM/MSM + Mesa freedreno (a3xx) + minigbm + drm_hwcomposer ----
PRODUCT_PACKAGES += \
    android.hardware.composer.hwc3-service.drm \
    android.hardware.graphics.allocator@4.0-service.minigbm_msm \
    android.hardware.graphics.mapper@4.0-impl.minigbm_msm \
    gralloc.minigbm_msm \
    libEGL_mesa \
    libGLESv1_CM_mesa \
    libGLESv2_mesa \
    libgallium_dri

# SurfaceFlinger work budget while it composes with the GPU (blur, transitions): 18 ms.
# The Adreno 330 has one ring without preemption, so the composition job waits for the app's
# job that is running. Measured on the notification shade (Perfetto, 75 Hz): SurfaceFlinger
# hands its job to the GPU 5.5 ms after its wake-up, the job takes 4.2 ms (p99 6.1) and an app
# job ahead of it up to 7.5 ms (SystemUI p90), i.e. done after 10 ms alone and after up to
# 17.6 ms behind an app job. With the default budget (period - 1 ms = 12.33 ms) 159-208 of
# ~1000 frames were "SurfaceFlinger GPU Deadline Missed"; with 18 ms 16-19. Only the early
# and GL-early offsets change (the frames SurfaceFlinger marks as GPU-composed or as part of
# a transition); the late offsets (overlay composition) and the app budget stay as they were.
# high_fps_* = 75 Hz (period 13.33 ms): 13.33 + 4.67 = 18 ms, app 25.67 ms as before.
# the others = 60 Hz (16.67 ms): 16.67 + 1.33 = 18 ms, app 20.67 ms as before.
PRODUCT_VENDOR_PROPERTIES += \
    ro.hardware.egl=mesa \
    ro.hardware.gralloc=minigbm_msm \
    ro.hardware.hwcomposer=drm \
    vendor.minigbm.debug=nocompression \
    ro.opengles.version=196608 \
    ro.surface_flinger.max_frame_buffer_acquired_buffers=3 \
    ro.surface_flinger.running_without_sync_framework=false \
    debug.sf.disable_backpressure=0 \
    debug.sf.high_fps_early_phase_offset_ns=-4666667 \
    debug.sf.high_fps_early_app_phase_offset_ns=-3666667 \
    debug.sf.high_fps_early_gl_phase_offset_ns=-4666667 \
    debug.sf.high_fps_early_gl_app_phase_offset_ns=-3666667 \
    debug.sf.early_phase_offset_ns=-1333333 \
    debug.sf.early_app_phase_offset_ns=-5333333 \
    debug.sf.early_gl_phase_offset_ns=-1333333 \
    debug.sf.early_gl_app_phase_offset_ns=-5333333 \
    debug.renderengine.backend=skiaglthreaded \
    debug.hwui.renderer=skiagl

# Background blur filter. SurfaceFlinger picks KawaseDarkmoon ("made for weak GPUs") for a
# device that sets this, KawaseDualFilterV2 otherwise. Only KawaseDarkmoon takes a scaled
# input, which lets RenderEngine draw the layers a blur fully covers at half size
# (ReducedBlurBackdrop). Measured on the Adreno 330 at 450 MHz during app launches, the
# SurfaceFlinger GPU job of a frame with a blur: 12.2 ms with V2 (189 frames), 8.2 ms on the
# reduced path with Darkmoon (143 of 215 frames) against the 13.33 ms frame, and vblanks
# missed 12.1 % -> 8.6 %. Screenshots of the settled blur are identical pixel for pixel.
# A system property: the name has no vendor property context, so init refuses to set it from
# /vendor/build.prop (vendor_init may not set default_prop).
PRODUCT_SYSTEM_PROPERTIES += \
    ro.evolution.glass_low_end=true

# The panel backlight belongs to the lights HAL (sysfs_leds). drm_hwcomposer would otherwise
# look through /sys/class/backlight at start to drive it as well and to switch bl_power with
# the display power mode; sepolicy refuses that (avc: denied { read } ... name="backlight"
# scontext=hal_graphics_composer_default at every boot). Tell it not to look, so one owner
# drives the backlight and nothing is denied.
PRODUCT_VENDOR_PROPERTIES += \
    ro.vendor.hwc.drm.sysfs_backlight=0

# (max_graphics 540x960 was tried and reverted: the boot animation layer then covered only the
# top-left quarter of the panel and drm_hwcomposer rejected planes. The real CPU hog was the
# shader-cache priming below.)

# RenderEngine::primeCache() draws every shader variant once at boot; on softpipe that kept the
# RenderEngine thread at 100% for many minutes and SurfaceFlinger composed nothing (black panel,
# empty screencap). Skip the priming; shaders compile lazily on first use.
PRODUCT_SYSTEM_PROPERTIES += \
    service.sf.prime_shader_cache=0

# OpenGL ES 3.0 (Adreno 330 / freedreno a3xx) — no Vulkan (turnip does not support a3xx).
# No android.hardware.opengles.aep either: the Android extension pack is GLES 3.1 with geometry
# and tessellation shaders, and this driver has neither (no GL_ANDROID_extension_pack_es31a,
# GL_EXT_geometry_shader, GL_EXT_tessellation_shader). It was declared until 12-09, so apps that
# require it counted the phone as supported.

# ---- Bluetooth address and wall clock daemons ----
PRODUCT_PACKAGES += ef60-btaddr ef60-timekeepd

# Radio HAL (modem QMI over QMUX). Started with the modem at boot unless
# persist.vendor.ef60.modem is set to 0, see init.msm8974.rc.
PRODUCT_PACKAGES += android.hardware.radio-service.ef60

# TelephonyRegistry (frameworks/base) sends org.codeaurora.intent.action.RADIO_POWER_STATE on every
# radio power change. LineageOS declares it a protected broadcast in QtiTelephonyCompat; without
# that package the system sent it unprotected ("Sending non-protected broadcast" at every boot), so
# any app could have sent the same intent.
PRODUCT_PACKAGES += QtiTelephonyCompat

# Without the telephony features the framework creates no Phone at all: no "phone" service,
# nothing asks the HAL for the baseband version or the SIM state (Settings: baseband "unknown").
# GSM/WCDMA/LTE through the QMI HAL; no IMS and no CDMA interface is implemented, so those
# features are not declared.
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.telephony.gsm.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.telephony.gsm.xml

# persist.vendor.ef60.modem: default on (a stored value wins). Preferred network type until the
# user chooses one: 9 = LTE/GSM/WCDMA.
PRODUCT_VENDOR_PROPERTIES += \
    persist.vendor.ef60.modem=1 \
    ro.telephony.default_network=9
# GNSS HAL on the modem's location engine (QMI LOC over QRTR); runs with the modem
PRODUCT_PACKAGES += android.hardware.gnss-service.ef60
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.location.gps.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.location.gps.xml

# ---- Vibrator (PM8941 vibrator, input FF rumble device "pm8xxx_vib_ffmemless") ----
PRODUCT_PACKAGES += \
    android.hardware.vibrator-service.ef60

# ---- Security: software KeyMint / Gatekeeper (no TrustZone apps on mainline) ----
PRODUCT_PACKAGES += \
    android.hardware.security.keymint-service.ef60 \
    android.hardware.gatekeeper-service.ef60

# ---- USB (configfs gadget, mainline ci_hdrc.0) ----
# USB debugging starts off (LineageOS default); Settings > Developer options turns it on.
PRODUCT_PACKAGES += \
    android.hardware.usb-service.ef60 \
    android.hardware.usb.gadget-service.ef60

# ---- Bluetooth (WCNSS BT via btqcomsmd → HCI socket) ----
PRODUCT_PACKAGES += \
    android.hardware.bluetooth-service.default
# Profile services: the Bluetooth module starts a profile only when its bluetooth.profile.*
# property is true (e.g. A2dpService.isEnabled(): BluetoothProperties...orElse(false)). Without
# these only GATT and ASHA ran: a headset bonded, then dropped the link after 30 s because no
# A2DP/AVRCP connection followed (2026-12-05 17:04, reason 0x13).
# HFP AG: call audio (SCO) of the WCN3680 does not go over HCI (btqcomsmd carries ACL and
# commands only), it is a PCM link to the LPASS internal BT-SCO ports; the primary audio HAL
# routes it (hardware offload path, the stack's default). LE Audio profiles: the controller
# (Bluetooth 4.x) has no isochronous channels.
# Class of device 90,2,12: telephony, object transfer, capturing, networking; phone / smartphone.
PRODUCT_PRODUCT_PROPERTIES += \
    bluetooth.device.class_of_device=90,2,12 \
    bluetooth.profile.a2dp.source.enabled=true \
    bluetooth.profile.avrcp.target.enabled=true \
    bluetooth.profile.gatt.enabled=true \
    bluetooth.profile.hfp.ag.enabled=true \
    bluetooth.profile.hid.device.enabled=true \
    bluetooth.profile.hid.host.enabled=true \
    bluetooth.profile.map.server.enabled=true \
    bluetooth.profile.opp.enabled=true \
    bluetooth.profile.pan.nap.enabled=true \
    bluetooth.profile.pan.panu.enabled=true \
    bluetooth.profile.pbap.server.enabled=true

# ---- Thermal (temperatures of the tsens zones; the kernel does the limiting) ----
PRODUCT_PACKAGES += \
    android.hardware.thermal-service.ef60

# ---- Wi-Fi (wcn36xx, nl80211). No vendor Wi-Fi HAL: the generic legacy HAL has no function table for this
# chip and fails to start (11-27), which blocks Wi-Fi enable; the framework drives wificond + wpa_supplicant directly. ----
PRODUCT_PACKAGES += \
    hostapd \
    libwpa_client \
    wpa_supplicant \
    Ef60WifiOverlay
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/wifi/wpa_supplicant.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/wpa_supplicant.conf \
    $(LOCAL_PATH)/configs/wifi/wpa_supplicant_overlay.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/wpa_supplicant_overlay.conf \
    $(LOCAL_PATH)/configs/wifi/p2p_supplicant_overlay.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/p2p_supplicant_overlay.conf
PRODUCT_VENDOR_PROPERTIES += \
    wifi.interface=wlan0
# Default regulatory country until telephony reports one: the IM-A900S/K/L are Korean-market
# models. With country 00 every 5 GHz channel is passive-scan only, and a scan that dwells
# half a beacon interval per channel then misses the access point (measured: 22 s to several
# minutes until Wi-Fi reconnects after being switched on, 1.8 s with KR).
# It has to be a product property: vendor/lineage sets "ro.boot.wificountrycode?=00" as a
# product property, the optional default is only dropped when the real value is in the same
# build.prop, and /product is read after /vendor.
PRODUCT_PRODUCT_PROPERTIES += \
    ro.boot.wificountrycode=KR

# ---- Modem support daemons (mainline remoteproc/QRTR) ----
PRODUCT_PACKAGES += \
    qrtr-cfg \
    qrtr-lookup \
    rmtfs \
    tqftpserv

# ---- Audio: AOSP HIDL wrapper + r_submix / USB / BT. The primary HAL and the audio policy are the
#      device's (codec wiring and amplifiers differ) ----
PRODUCT_PACKAGES += \
    android.hardware.audio.service \
    android.hardware.audio@7.1-impl \
    android.hardware.audio.effect@7.0-impl \
    audio.r_submix.default \
    audio.usb.default \
    audio.bluetooth.default \
    android.hardware.bluetooth.audio-impl
PRODUCT_COPY_FILES += \
    frameworks/av/services/audiopolicy/config/audio_policy_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_volumes.xml \
    frameworks/av/services/audiopolicy/config/default_volume_tables.xml:$(TARGET_COPY_OUT_VENDOR)/etc/default_volume_tables.xml \
    frameworks/av/media/libeffects/data/audio_effects.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_effects.xml \
    frameworks/av/services/audiopolicy/config/r_submix_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/r_submix_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/usb_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/usb_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/bluetooth_audio_policy_configuration_7_0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/bluetooth_audio_policy_configuration_7_0.xml

# ---- Media: software Codec2 only (msm8974 Venus is not supported upstream) ----
PRODUCT_COPY_FILES += \
    frameworks/av/media/libstagefright/data/media_codecs_google_c2.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_google_c2.xml \
    frameworks/av/media/libstagefright/data/media_codecs_google_c2_audio.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_google_c2_audio.xml \
    frameworks/av/media/libstagefright/data/media_codecs_google_c2_video.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_google_c2_video.xml \
    $(LOCAL_PATH)/configs/media/media_codecs.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs.xml

# ---- Init / ueventd (fstab and init.${ro.hardware}.rc, which imports these, are the device's) ----
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/bin/ef60-rproc.sh:$(TARGET_COPY_OUT_VENDOR)/bin/ef60-rproc.sh \
    $(LOCAL_PATH)/rootdir/bin/ef60-gpu-gate.sh:$(TARGET_COPY_OUT_VENDOR)/bin/ef60-gpu-gate.sh \
    $(LOCAL_PATH)/rootdir/bin/ef60-bootlog.sh:$(TARGET_COPY_OUT_VENDOR)/bin/ef60-bootlog.sh \
    $(LOCAL_PATH)/rootdir/etc/init.msm8974.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.msm8974.rc \
    $(LOCAL_PATH)/rootdir/etc/init.msm8974.usb.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.msm8974.usb.rc \
    $(LOCAL_PATH)/rootdir/etc/init.msm8974.metadata.rc:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/init/init.msm8974.metadata.rc \
    $(LOCAL_PATH)/rootdir/etc/ueventd.msm8974.rc:$(TARGET_COPY_OUT_VENDOR)/etc/ueventd.rc \
    system/core/libprocessgroup/profiles/cgroups.json:$(TARGET_COPY_OUT_VENDOR)/etc/cgroups.json \
    system/core/libprocessgroup/profiles/task_profiles.json:$(TARGET_COPY_OUT_VENDOR)/etc/task_profiles.json

# Keylayouts
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/keylayout/pm8941_pwrkey.kl:$(TARGET_COPY_OUT_VENDOR)/usr/keylayout/pm8941_pwrkey.kl

# Overlays
DEVICE_PACKAGE_OVERLAYS += $(LOCAL_PATH)/overlay
PRODUCT_ENFORCE_RRO_TARGETS := *

# Soong namespaces
PRODUCT_SOONG_NAMESPACES += \
    $(LOCAL_PATH) \
    external/v4l2_codec2

# ---- Venus hardware video codecs: V4L2 Codec2 service (docs/VIDEO_DECODER.md) ----
# The service is an AIDL Codec2 store: the framework only uses AIDL stores with
# media.c2.hal.selection=aidl. The store declares only the components named by the
# ro.vendor.v4l2_codec2.*.supported.* properties: H.264 and VP8, decoding and encoding
# (the hardware has no VP9/AV1 and this firmware no HEVC; the decoder node also lists MPEG-4,
# MPEG-2, H.263 and VC-1, which v4l2_codec2 has no components for). The encoder needs the kernel with
# "venus: venc: no 8x8 transform property for HFI 1xx/3xx" (da481f9bb) and the v4l2_codec2
# patches 0009..0011; with an older kernel its session does not start and MediaCodec reports an
# error instead of falling back to the software encoder.
PRODUCT_PACKAGES += \
    android.hardware.media.c2-service-v4l2 \
    libc2plugin_store
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/media/codec2.vendor.ext.policy:$(TARGET_COPY_OUT_VENDOR)/etc/seccomp_policy/android.hardware.media.c2-extended-seccomp_policy \
    $(LOCAL_PATH)/configs/media/media_codecs_v4l2.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_v4l2.xml
PRODUCT_VENDOR_PROPERTIES += \
    media.c2.hal.selection=aidl \
    ro.vendor.v4l2_codec2.decoder.supported.h264=true \
    ro.vendor.v4l2_codec2.decoder.supported.vp8=true \
    ro.vendor.v4l2_codec2.encoder.supported.h264=true \
    ro.vendor.v4l2_codec2.encoder.supported.vp8=true \
    ro.vendor.v4l2_codec2.decode_concurrent_instances=1 \
    ro.vendor.v4l2_codec2.encode_concurrent_instances=1 \
    debug.stagefright.c2-poolmask=0xfc0000

# Encoder input surfaces (video recording, screen recording): with only AIDL Codec2 stores and no
# OMX service, MediaCodec.createPersistentInputSurface() fell back to OMX and failed ("Failed to
# connect to OMX to create persistent input surface"; the camera app could not record). -1 = use
# the Codec2 input surface of the first store that offers one (the software store).
PRODUCT_VENDOR_PROPERTIES += \
    debug.stagefright.c2inputsurface=-1

# ---- Fingerprint: rear FPC1080 swipe sensor (drivers/misc/fpc1080.c), stock CrucialTec
# matcher, legacy module fingerprint.fpc1080 (ro.hardware.fingerprint) behind the HIDL 2.1
# default service.
# No TEE: declared BIOMETRIC_WEAK (overlay config_biometric_sensors), docs/FINGERPRINT.md ----
PRODUCT_PACKAGES += \
    android.hardware.biometrics.fingerprint@2.1-service \
    fingerprint.fpc1080
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.fingerprint.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.fingerprint.xml

# ---- NFC: NXP PN547 on BLSP1 I2C6 (drivers/misc/nxp-pn547.c, /dev/pn547), NXP NCI HAL
# hardware/nxp/nfc/pn8x. The RF/clock configuration is the device's. The firmware library is
# not shipped: the HAL then keeps the firmware already in the controller (no flash writes). ----
PRODUCT_PACKAGES += \
    android.hardware.nfc@1.2-service
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.nfc.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.nfc.xml \
    frameworks/native/data/etc/android.hardware.nfc.hce.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.nfc.hce.xml \
    frameworks/native/data/etc/android.hardware.nfc.hcef.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.nfc.hcef.xml
