# Arkanoid

Godot 4.7.2 Standard / GDScript / Compatibility

[GitHub](https://github.com/xcliming-svg/arkanoid) · [Actions](https://github.com/xcliming-svg/arkanoid/actions) · [Pages preview (after deployment)](https://xcliming-svg.github.io/arkanoid/)

## Current scope
Development environment only. Gameplay and artwork are not implemented. The startup scene is a temporary validation screen. The old HTML demo is a visual reference only: see [reference notes](docs/reference.md).

## Local run
Open project.godot with Godot 4.7.2 Standard and press F5. Install matching export templates for local export. Set the console binary on PATH as godot (or godot_console), or supply its path to tools/verify.ps1.

PowerShell, from this directory:
```powershell
.\tools\verify.ps1
.\tools\verify.ps1 -Godot "C:\path\Godot_v4.7.2-stable_win64_console.exe" -Export
```

## GitHub Pages
Configure Settings > Pages > Build and deployment > Source = GitHub Actions. Push to main triggers import, startup smoke test, Web export and deploy. PRs build but do not deploy. Verify the Actions job succeeded, then open the Pages URL. Web export is single-threaded for static hosting; no cross-origin isolation headers are required for threads.

## Workflow
SE edits local files → validate locally → commit/push → Actions builds → Pages preview. The repository is public; only cleared assets may be committed. No forced pushes.
