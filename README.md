# Arkanoid

Godot 4.7.2 Standard / GDScript / Compatibility

[GitHub](https://github.com/xcliming-svg/arkanoid) · [Actions](https://github.com/xcliming-svg/arkanoid/actions) · [Pages preview (after deployment)](https://xcliming-svg.github.io/arkanoid/)

## Current scope
Foundation UI and V5 skill system: 39 skill definitions, 53 AND/OR relationships, session-local growth and loadout, separate cast/upgrade input, battle timing and world request contracts. Legion V2.1 combat implementation is present in scripts/legion and data/legion: stage scheduling, enemy simulation, projectile and V5 world adapter, and Battle HUD integration. Local implementation checks passed 14/14 (Godot import/startup, Native and Web QA, checkpoint parity). Independent natural P0 battles at the recommended tiers, seed 501, completed 16/16 with 1 win and 15 defeats; balance, performance, and full late-stage entry acceptance remain outstanding. See [natural combat results](docs/ARKANOID_LEGION_NATURAL_COMBAT_V2_1.md). The authoritative 134-item work list is [docs/ARKANOID_LEGION_EXECUTION_CHECKLIST.md](docs/ARKANOID_LEGION_EXECUTION_CHECKLIST.md). The product lower boundary removes ordinary balls immediately; only active wide-shield reflection applies there. Historical rebound policies remain explicit diagnostic options. V1 persistence remains unchanged; the campaign stage is session-local. The licensed original monster atlas and import metadata are tracked for private project source use at the user's request. Game exports include the atlas at assets/legion/spritesheet.png; do not push the original asset to a public repository. Older checkouts without it use fallback art. Korean UI uses the bundled Fusion Pixel Font 10px proportional (2026.11.10). See [architecture](docs/architecture.md), [implementation plan](docs/foundation_implementation_plan.md), and [read-only reference notes](docs/reference.md).

## Local run
Open project.godot with Godot 4.7.2 Standard and press F5. Install matching export templates for local export. Set the console binary on PATH as godot (or godot_console), or supply its path to tools/verify.ps1.

PowerShell, from this directory:
```powershell
.\tools\verify.ps1
.\tools\verify.ps1 -Godot "C:\path\Godot_v4.7.2-stable_win64_console.exe" -Export
godot --headless --path . --script res://tests/foundation_runner.gd
.\tools\verify_legion.ps1 -Resume
.\tools\verify_legion.ps1 -Full -Export -Resume

# Implementation-only is the default above: functional, native/Web and checkpoint parity.
# Balance and entry diagnostics remain explicit; full acceptance is separate.
.\tools\verify_legion.ps1 -Full -Resume -DevTarget All
.\tools\verify_legion.ps1 -Full -Export -Resume -Acceptance

# Include the separately deferred performance suite:
.\tools\verify_legion.ps1 -Full -Export -Resume -Performance
```

The scenario runner uses a random isolated user:// test directory and prints
`ARKANOID_FOUNDATION_OK` only when every assertion passes. It never accesses the
normal progress or settings files. It is excluded from Web exports. This does
not substitute for real native-window or browser QA. See architecture for
additional checks and known limitations.

Font provenance: [official Fusion Pixel release](https://github.com/TakWolf/fusion-pixel-font/releases/tag/2026.11.10), `assets/ui/fonts/SOURCE.txt`, `OFL.txt` and `LICENSES/`. The seven original regional TTFs are included. To independently retrieve and verify them, run `.\tools\install_fusion_font.ps1` from the repository root. Native GUI QA: `godot --path . --script res://tests/native_ui_runner.gd`; local Chrome/Edge Web QA after export: `node tools/web_qa.mjs` (Node with built-in WebSocket, no extra packages). QA output is under ignored `build/`.

V5 requirements: [original plan](docs/SKILL_SYSTEM_V5_IMPLEMENTATION_PLAN.md), [development spec](docs/SKILL_SYSTEM_V5_DEVELOPMENT_SPEC.md). Local V5 acceptance: `tools/ui/final_acceptance.ps1 -Godot <console executable> -V5`. Logs and captures: `build/v5_acceptance/`, browser output `build/web_qa_*/`. Local export is not deployment.

## GitHub Pages
Configure Settings > Pages > Build and deployment > Source = GitHub Actions. Push to main triggers import, startup smoke test, Web export and deploy. PRs build but do not deploy. Verify the Actions job succeeded, then open the Pages URL. Web export is single-threaded for static hosting; no cross-origin isolation headers are required for threads.

## Workflow
SE edits local files → validate locally → commit/push → Actions builds → Pages preview. The user intends to make the repository private. Verify remote visibility is private before pushing the restricted atlas; do not distribute it as a standalone asset. No forced pushes.
