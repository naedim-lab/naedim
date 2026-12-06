#pragma once
#if __has_include("CameraConfig.local.h")
#include "CameraConfig.local.h"
#else
constexpr char kCameraSsid[] = "Naedim-Camera";
constexpr char kCameraPassword[] = "";
constexpr char kCameraApiToken[] = "";
#endif
// The haptic driver uses the SD card pins.
constexpr uint8_t kCameraMotorLeftPin = 13, kCameraMotorCenterPin = 14, kCameraMotorRightPin = 15;
constexpr int kCameraDriverFaultPin = -1;
constexpr bool kCameraMirror = false, kCameraFlip = false;
