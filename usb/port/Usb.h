/*
 * Copyright (C) 2026 The LineageOS Project
 * SPDX-License-Identifier: Apache-2.0
 *
 * USB port HAL for the micro USB port of the ef60. There is no Type-C controller and so no
 * /sys/class/typec; the state of the port comes from extcon (cable and ID pin) and from the
 * charger detection of the USB PHY.
 */

#pragma once

#include <aidl/android/hardware/usb/BnUsb.h>
#include <aidl/android/hardware/usb/IUsbCallback.h>

#include <memory>
#include <mutex>
#include <string>

namespace aidl::android::hardware::usb {

class Usb : public BnUsb {
  public:
    Usb();

    ::ndk::ScopedAStatus enableContaminantPresenceDetection(const std::string& portName,
                                                            bool enable,
                                                            int64_t transactionId) override;
    ::ndk::ScopedAStatus enableUsbData(const std::string& portName, bool enable,
                                       int64_t transactionId) override;
    ::ndk::ScopedAStatus enableUsbDataWhileDocked(const std::string& portName,
                                                  int64_t transactionId) override;
    ::ndk::ScopedAStatus queryPortStatus(int64_t transactionId) override;
    ::ndk::ScopedAStatus setCallback(const std::shared_ptr<IUsbCallback>& callback) override;
    ::ndk::ScopedAStatus switchRole(const std::string& portName, const PortRole& role,
                                    int64_t transactionId) override;
    ::ndk::ScopedAStatus limitPowerTransfer(const std::string& portName, bool limit,
                                            int64_t transactionId) override;
    ::ndk::ScopedAStatus resetUsbPort(const std::string& portName, int64_t transactionId) override;

  private:
    // Waits for changes of the port and reports them.
    void monitor();
    void notifyPortStatusLocked();

    std::mutex mLock;
    std::shared_ptr<IUsbCallback> mCallback;
};

}  // namespace aidl::android::hardware::usb
