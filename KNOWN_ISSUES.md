# Known Issues

The UE5 issues below are closed as no longer applicable after the move to Godot.

## UE5-MOD-001 — `TouchlineUE5` module not found
- Status: Closed (engine changed).
- Error: `The game module 'TouchlineUE5' could not be found. Please ensure that this module exists and that it is compiled.`
- Investigate exact project folder structure, `.uproject` module name, `Source/TouchlineUE5/TouchlineUE5.Build.cs`, module `.cpp`, API macro, and both target files.
- Regenerate project files using the installed UE 5.5.4 toolchain and build `TouchlineUE5Editor` for Win64 Development Editor.
- Capture and fix the first compiler error. Do not assume success just because project files were generated.

## UE5-MOD-002 — Generate Visual Studio project files menu missing
- Status: Closed (engine changed).
- Right-click menu may be hidden by Windows 11's “Show more options” or Unreal shell integration may not be registered.
- Confirm UE 5.5.4 installation path and use its project-file generation scripts/toolchain.

## Legacy project
- Import current legacy source before recording unresolved legacy bugs.
