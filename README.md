# DERBI

Android football game targeting Android phones and Android TV / Google TV.

## Device support
- Android phone: touch controls.
- Android TV / Google TV: Leanback launcher and controller-first navigation.
- Bluetooth HID controllers: Web Gamepad API where available, with native Android key-event fallback in the WebView.

## Controller layout
| Input | Action |
|---|---|
| Left stick / D-pad | Move / navigate |
| Right stick | Aim (when exposed by Gamepad API) |
| A / Cross | Pass / confirm |
| B / Circle | Back |
| X / Square | Lob |
| Y / Triangle | Through ball |
| L1 / LB | Switch player |
| R1 / RB | Tackle |
| L2 / LT | Sprint |
| R2 / RT (hold) | Charge shot |
| Start | Confirm / menu |

The native Android activity forwards standard controller key events into the shared game keyboard bindings. Analog sticks and rumble depend on WebView Gamepad API support on the device.

## Build requirements
JDK 17 and Android SDK are required. Keep release signing keys and passwords in local, untracked `android/local.properties`; never commit `.jks` files.


## New native direction (December 2026)
The product target has been narrowed to **Android phones only**. Android TV / Google TV, browser and PWA targets are no longer in scope. The new native Godot 4 project is in [`native/`](native/README.md). It is intended to replace the WebView runtime; the legacy browser/WebView build is not the target for future development.

The native project currently contains an early 3D gameplay foundation. It is not yet a finished commercial football game and does not yet include a verified Android APK. See [the production roadmap](native/README.md) for the current scope and build requirements.
