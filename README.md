# device/pantech/msm8974-common — Pantech MSM8974 phones on LineageOS 23.2 + mainline Linux 7.3

The part of the device trees that belongs to the MSM8974 platform and to the userspace used with a
mainline kernel. It does not build anything by itself: a device tree includes it.

| Used by | Path |
|---|---|
| VEGA Secret UP (IM-A900S/K/L) | `device/pantech/ef60` |

Only ef60 has been built and run with it. The tree was separated from `device/pantech/ef60`, and its
history is the history of that tree up to the separation, so `git log --follow` and `git blame` lead to
the change that introduced a line. For the local manifest and the build steps see the README of the
device tree.

## How a device uses it

- `BoardConfig.mk`: `include device/pantech/msm8974-common/BoardConfigCommon.mk`, then
  `TARGET_PREBUILT_KERNEL`, `BOARD_QCDT_IMAGE` (the QCDT dt.img that `mkbootimg.mk` packs),
  `BOARD_KERNEL_CMDLINE`, the partition sizes and the recovery fstab.
- `device.mk`: `$(call inherit-product, device/pantech/msm8974-common/msm8974.mk)`
- `init.${ro.hardware}.rc` of the device mounts its fstab and imports `init.msm8974.rc` and
  `init.msm8974.usb.rc` from `/vendor/etc/init/hw`. For each trigger init runs the actions of the
  importing file first. The USB product string is written by the device.
- `patches/apply-patches.sh` of the device runs the script here with `--with <its patches>`.

## Contents

| Here | Left to the device |
|---|---|
| CPU, boot image layout and QCDT packing (`mkbootimg.mk`, `tools/mkqcdt*.py`) | kernel, dt.img, command line, partitions |
| DRM/MSM, Mesa freedreno, minigbm, drm_hwcomposer, GPU gate | display size and density, refresh rates, backlight |
| Venus codecs (`configs/media`) | media profiles |
| RIL (`radio/`), GNSS (`gnss/`), modem helpers, Wi-Fi, Bluetooth address, wall clock (`tools/`) | NFC RF configuration |
| KeyMint, Gatekeeper, thermal, PM8941 vibrator, USB gadget, FPC1080 fingerprint | audio, camera, sensors, lights, power, touch, health and charging HALs |
| init and SELinux rules of the above, ueventd, VINTF manifest and matrices | fstab, sysfs nodes by I2C/SPI address and their labels |
| platform patches needed by the mainline kernel and by 32-bit ARM | patches for the device's own settings pages |

Modules, services, properties and SELinux types keep the names they had in the ef60 tree
(`android.hardware.*-service.ef60`, `vendor.ef60.*`, `ef60_*`): they are stored in /data, in labels and
in settings of installed phones, and renaming them would change behaviour for no gain. In this tree
the name means "this port", not the device.
