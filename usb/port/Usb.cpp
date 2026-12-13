/*
 * Copyright (C) 2026 The LineageOS Project
 * SPDX-License-Identifier: Apache-2.0
 */

#define LOG_TAG "usb-port-ef60"

#include "Usb.h"

#include <android-base/file.h>
#include <android-base/logging.h>
#include <android-base/strings.h>
#include <android-base/unique_fd.h>
#include <cutils/uevent.h>

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <string.h>
#include <unistd.h>

#include <thread>
#include <vector>

namespace aidl::android::hardware::usb {

using ::android::base::ReadFileToString;
using ::android::base::Split;
using ::android::base::Trim;
using ::android::base::unique_fd;
using ::ndk::ScopedAStatus;

namespace {

constexpr char kPortName[] = "usb0";
constexpr char kExtcon[] = "/sys/class/extcon";
// Result of the BC1.2 detection: none, sdp, cdp, dcp or unknown. The kernel notifies pollers.
constexpr char kChargerType[] =
        "/sys/devices/platform/soc/f9a55000.usb/ci_hdrc.0/ci_hdrc.0.ulpi/charger_type";
constexpr int kUeventSize = 2048;

struct Cable {
    bool vbus = false;  // EXTCON_USB: there is power on the cable
    bool host = false;  // EXTCON_USB_HOST: the ID pin is grounded (OTG adapter)
};

// Two extcon devices: the VBUS detection of the charger and the ID pin of the PM8941. Their
// numbers depend on the probe order, so look at the cables of all of them.
Cable readCable() {
    Cable cable;
    std::unique_ptr<DIR, decltype(&closedir)> dir(opendir(kExtcon), closedir);
    if (!dir) {
        PLOG(ERROR) << kExtcon;
        return cable;
    }
    while (const dirent* entry = readdir(dir.get())) {
        if (entry->d_name[0] == '.') continue;
        const std::string path = std::string(kExtcon) + "/" + entry->d_name + "/state";
        std::string state;
        if (!ReadFileToString(path, &state)) {
            PLOG(ERROR) << path;
            continue;
        }
        for (const auto& line : Split(state, "\n")) {
            if (line == "USB=1") cable.vbus = true;
            if (line == "USB-HOST=1") cable.host = true;
        }
    }
    return cable;
}

PortStatus readPortStatus() {
    PortStatus status;
    status.portName = kPortName;
    status.supportedModes = {PortMode::DRP};
    // The ID pin alone decides about the roles.
    status.canChangeMode = false;
    status.canChangeDataRole = false;
    status.canChangePowerRole = false;
    status.usbDataStatus = {UsbDataStatus::ENABLED};
    status.supportedContaminantProtectionModes = {ContaminantProtectionMode::NONE};
    status.powerBrickStatus = PowerBrickStatus::UNKNOWN;

    const Cable cable = readCable();
    if (cable.host) {
        // The VBUS that is seen then is the one that the phone supplies.
        status.currentMode = PortMode::DFP;
        status.currentPowerRole = PortPowerRole::SOURCE;
        status.currentDataRole = PortDataRole::HOST;
    } else if (cable.vbus) {
        std::string type;
        if (!ReadFileToString(kChargerType, &type)) PLOG(ERROR) << kChargerType;
        type = Trim(type);
        status.currentMode = PortMode::UFP;
        status.currentPowerRole = PortPowerRole::SINK;
        if (type == "dcp") {
            // The data lines of a wall charger are shorted, there is nothing to talk to.
            status.currentDataRole = PortDataRole::NONE;
            status.powerBrickStatus = PowerBrickStatus::CONNECTED;
        } else {
            status.currentDataRole = PortDataRole::DEVICE;
            if (type == "sdp" || type == "cdp") {
                status.powerBrickStatus = PowerBrickStatus::NOT_CONNECTED;
            }
        }
    }
    return status;
}

}  // namespace

Usb::Usb() {
    std::thread([this] { monitor(); }).detach();
}

void Usb::monitor() {
    unique_fd uevents(uevent_open_socket(64 * 1024, true));
    if (uevents < 0) {
        PLOG(FATAL) << "uevent socket";
    }
    fcntl(uevents, F_SETFL, O_NONBLOCK);
    unique_fd charger(open(kChargerType, O_RDONLY | O_CLOEXEC));
    if (charger < 0) PLOG(ERROR) << kChargerType;

    for (;;) {
        pollfd fds[] = {{uevents.get(), POLLIN, 0}, {charger.get(), POLLPRI | POLLERR, 0}};
        // sysfs reports a change only after the current value has been read.
        char buf[kUeventSize + 2];
        if (charger >= 0) pread(charger, buf, kUeventSize, 0);
        if (TEMP_FAILURE_RETRY(poll(fds, 2, -1)) < 0) {
            PLOG(FATAL) << "poll";
        }

        bool changed = fds[1].revents != 0;
        ssize_t n;
        while ((n = uevent_kernel_multicast_recv(uevents, buf, kUeventSize)) > 0) {
            if (n >= kUeventSize) continue;
            buf[n] = buf[n + 1] = '\0';
            for (const char* s = buf; *s; s += strlen(s) + 1) {
                if (!strcmp(s, "SUBSYSTEM=extcon")) changed = true;
            }
        }
        if (changed) {
            std::lock_guard<std::mutex> lock(mLock);
            notifyPortStatusLocked();
        }
    }
}

void Usb::notifyPortStatusLocked() {
    if (!mCallback) return;
    const PortStatus status = readPortStatus();
    LOG(INFO) << "mode " << toString(status.currentMode) << ", power "
              << toString(status.currentPowerRole) << ", data " << toString(status.currentDataRole)
              << ", power brick " << toString(status.powerBrickStatus);
    ScopedAStatus ret = mCallback->notifyPortStatusChange({status}, Status::SUCCESS);
    if (!ret.isOk()) LOG(ERROR) << "notifyPortStatusChange: " << ret.getDescription();
}

ScopedAStatus Usb::setCallback(const std::shared_ptr<IUsbCallback>& callback) {
    std::lock_guard<std::mutex> lock(mLock);
    mCallback = callback;
    return ScopedAStatus::ok();
}

ScopedAStatus Usb::queryPortStatus(int64_t transactionId) {
    std::lock_guard<std::mutex> lock(mLock);
    notifyPortStatusLocked();
    if (mCallback) mCallback->notifyQueryPortStatus("all", Status::SUCCESS, transactionId);
    return ScopedAStatus::ok();
}

// What follows needs a Type-C controller or a switch for the data lines. This port has neither.

ScopedAStatus Usb::switchRole(const std::string& portName, const PortRole& role,
                              int64_t transactionId) {
    std::lock_guard<std::mutex> lock(mLock);
    if (mCallback) {
        mCallback->notifyRoleSwitchStatus(portName, role, Status::NOT_SUPPORTED, transactionId);
    }
    return ScopedAStatus::ok();
}

ScopedAStatus Usb::enableUsbData(const std::string& portName, bool enable, int64_t transactionId) {
    std::lock_guard<std::mutex> lock(mLock);
    if (mCallback) {
        mCallback->notifyEnableUsbDataStatus(portName, enable, Status::NOT_SUPPORTED,
                                             transactionId);
    }
    return ScopedAStatus::ok();
}

ScopedAStatus Usb::enableUsbDataWhileDocked(const std::string& portName, int64_t transactionId) {
    std::lock_guard<std::mutex> lock(mLock);
    if (mCallback) {
        mCallback->notifyEnableUsbDataWhileDockedStatus(portName, Status::NOT_SUPPORTED,
                                                        transactionId);
    }
    return ScopedAStatus::ok();
}

ScopedAStatus Usb::enableContaminantPresenceDetection(const std::string& portName, bool enable,
                                                      int64_t transactionId) {
    std::lock_guard<std::mutex> lock(mLock);
    if (mCallback) {
        mCallback->notifyContaminantEnabledStatus(portName, enable, Status::NOT_SUPPORTED,
                                                  transactionId);
    }
    return ScopedAStatus::ok();
}

ScopedAStatus Usb::limitPowerTransfer(const std::string& portName, bool limit,
                                      int64_t transactionId) {
    std::lock_guard<std::mutex> lock(mLock);
    if (mCallback) {
        mCallback->notifyLimitPowerTransferStatus(portName, limit, Status::NOT_SUPPORTED,
                                                  transactionId);
    }
    return ScopedAStatus::ok();
}

ScopedAStatus Usb::resetUsbPort(const std::string& portName, int64_t transactionId) {
    std::lock_guard<std::mutex> lock(mLock);
    if (mCallback) {
        mCallback->notifyResetUsbPortStatus(portName, Status::NOT_SUPPORTED, transactionId);
    }
    return ScopedAStatus::ok();
}

}  // namespace aidl::android::hardware::usb
