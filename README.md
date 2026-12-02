# Castle Arkanoid

Godot 4 Standard (GDScript), Windows PC / Steam target.
Initial renderer: Compatibility. Logical resolution: 1024 x 576, 16:9.
The existing demo/ is a design reference, excluded from Godot imports by .gdignore.

## Open and test

Install Godot 4 Standard (not .NET): https://godotengine.org/download/windows/
Open project.godot in Godot. Press F5 to run. The output should include CASTLE_ARKANOID_READY.

From PowerShell, if Godot is on PATH:

```powershell
godot --version
godot --headless --path . --import
godot --headless --path . --quit-after 10
godot --path . --editor
```

If Godot is not on PATH, use its full executable path (prefer the Windows console executable for headless checks).
For Windows exports, install the matching export templates from Editor > Manage Export Templates when needed.
Steam integration and gameplay are intentionally not implemented.

## GitHub development preview

Godot version for CI: 4.7.2 stable (Standard, GDScript). Keep the local editor version aligned.
Source: https://github.com/xcliming-svg/castle-arkanoid
Preview (after Pages is enabled and the first deployment succeeds): https://xcliming-svg.github.io/castle-arkanoid/
CI: https://github.com/xcliming-svg/castle-arkanoid/actions

The Web preset is single-threaded for GitHub Pages. The workflow imports, smoke-tests, exports, and deploys on pushes to main. Enable GitHub Actions as the Pages source in repository Settings > Pages. The local-only demo/ and reference PNG are excluded from Git; check asset redistribution rights before adding any third-party asset to assets/. Steam integration and native release builds are separate future steps.
