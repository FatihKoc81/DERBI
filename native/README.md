# DERBI — Native Android 3D

This is the native Godot 4 project direction. Browser, PWA and WebView are not the target. Android phones only; Android TV support is intentionally out of scope.

## Included foundation
- Native Godot 4 3D scene
- Full-size 108m × 70m pitch, night stadium bowl, floodlights and goals
- 22 procedural player figures and a rigid-body 3D ball
- Player movement, basic opponent positioning, pass/shot/tackle/player switching
- Follow camera, match clock and score HUD
- Controller-first mapping for Bluetooth gamepads
- Mobile renderer, MSAA and high-resolution shadow baseline

## Controls
Left stick: move · A/Cross: pass · B/Circle: shoot · X/Square: tackle · Y/Triangle: through ball · L1: switch player · L2: sprint · Start: pause.

## Build
Open this folder in Godot 4.4+ and install Android export templates. Set Android SDK/JDK in Editor Settings, then export the arm64 APK. This package does not claim to include a built APK.

## Production status
This is the native 3D foundation, not a finished PES/FIFA-level release. Current player models, crowd, animation and match AI are procedural placeholders. Photoreal licensed player assets, motion capture, advanced ball control, tactical AI, audio and full mobile UI are the next production milestones.