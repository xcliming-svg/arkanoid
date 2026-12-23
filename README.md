# Arkanoid

Godot 4.7.2 Standard / GDScript / Compatibility

[GitHub](https://github.com/xcliming-svg/arkanoid) · [Actions](https://github.com/xcliming-svg/arkanoid/actions) · [Pages preview (after deployment)](https://xcliming-svg.github.io/arkanoid/)

## Current scope
Foundation UI and V5 skill system: 39 skill definitions, 53 AND/OR relationships, session-local growth and loadout, separate cast/upgrade input, battle timing and world request contracts. Actual projectile/enemy physics, world placement, final artwork and audio content remain separate. V1 persistence remains unchanged. Korean UI uses the bundled Fusion Pixel Font 10px proportional (2026.11.10). See [architecture](docs/architecture.md), [implementation plan](docs/foundation_implementation_plan.md), and [read-only reference notes](docs/reference.md).

## Local run
Open project.godot with Godot 4.7.2 Standard and press F5. Install matching export templates for local export. Set the console binary on PATH as godot (or godot_console), or supply its path to tools/verify.ps1.

PowerShell, from this directory:
```powershell
.\tools\verify.ps1
.\tools\verify.ps1 -Godot "C:\path\Godot_v4.7.2-stable_win64_console.exe" -Export
godot --headless --path . --script res://tests/foundation_runner.gd
```

The scenario runner uses a random isolated user:// test directory and prints
`ARKANOID_FOUNDATION_OK` only when every assertion passes. It never accesses the
normal progress or settings files. It is excluded from Web exports. This does
not substitute for real native-window or browser QA. See architecture for
additional checks and known limitations.

Font provenance: [official Fusion Pixel release](https://github.com/TakWolf/fusion-pixel-font/releases/tag/2026.11.10), `assets/ui/fonts/SOURCE.txt`, `OFL.txt` and `LICENSES/`. The seven original regional TTFs are included. To independently retrieve and verify them, run `.\tools\install_fusion_font.ps1` from the repository root. Native GUI QA: `godot --path . --script res://tests/native_ui_runner.gd`; local Chrome/Edge Web QA after export: `node tools/web_qa.mjs` (Node with built-in WebSocket, no extra packages). QA output is under ignored `build/`.

V5 requirements: [original plan](docs/SKILL_SYSTEM_V5_IMPLEMENTATION_PLAN.md), [development spec](docs/SKILL_SYSTEM_V5_DEVELOPMENT_SPEC.md). Local V5 acceptance: `tools/ui/final_acceptance.ps1 -Godot <console executable> -V5`. Logs and captures: `build/v5_acceptance/`, browser output `build/web_qa_*/`. Local export is not deployment.

## GitHub Pages
Configure Settings > Pages > Build and deployment > Source = GitHub Actions.

- [Main game](https://xcliming-svg.github.io/arkanoid/) — main branch, existing production verification gates.
- [Development game](https://xcliming-svg.github.io/arkanoid/devel/) — devel branch, export-only experimental build using public assets (no private drop-texture restoration).
- [Monster guide](https://xcliming-svg.github.io/arkanoid/monster-guide/) — retained verified guide from main.

The two build workflows publish separate artifacts. The default-branch `publish-pages.yml` collects the latest successful, unexpired main game, main guide and devel artifacts into a single Pages snapshot, preserving both paths on either branch's updates. Pull requests build but do not deploy. If a required artifact has expired, rebuild that branch (or explicitly refresh the main guide if required) and retry publication; a failed assembly does not replace the live site. The devel export performs campaign generation, import, export and file checks, not gameplay/QA. Verify both the build and publish jobs succeeded before opening the deployed URL. Web export is single-threaded for static hosting; no cross-origin isolation headers are required for threads.

## Workflow
SE edits local files → validate locally → commit/push → Actions builds → Pages preview. The repository is public; only cleared assets may be committed. No forced pushes.

## Drop economy V1
- Approved rules: [implementation plan](docs/ARKANOID_DROP_ECONOMY_IMPLEMENTATION_PLAN.md), [development spec](docs/ARKANOID_DROP_ECONOMY_DEVELOPMENT_SPEC.md). Coins and hearts are created on enemy death, fall in the battlefield, and apply at wall arrival. A surviving battle settles remaining drops before its result; defeat discards pending rewards.
- New campaigns start with zero coins (explicit requirement override). Existing V1 campaign balances, price formula, refunds and save schema remain unchanged. Each heart restores up to 2 HP. Economy upgrades are sampled at death, not collection.
- Local game assets use Willosuna's Pixel Cursors & Icons under the sibling `pixel-cursors-icons-r4/x1/` folder. The verifier regenerates the four 7×7 orb variants and copies 9×9 coin / 9×8 heart files into ignored `local/drop_economy/`, recording original and output SHA-256 values and palette mapping in `SOURCE.md`. The source pack is not copied into the repository. A checkout without these files uses fallback rendering; asset and exported pack checks are required to pass. Do not publicly distribute the image files as a pack.
- Local acceptance: `powershell -NoProfile -ExecutionPolicy Bypass -File tools/verify_drop_economy.ps1` (optional `-Godot <4.7.2 console executable>`). For test-only UI corrections, `-QaRetryFrom <passing-core-run-id>` reruns Native UI and isolated Web QA without restarting the existing zero-coin balance matrix; it checks the prior core results, HEAD, document and texture hashes, and uses a new run folder. Do not use this mode after gameplay source changes. The script records each check, captures and logs under `build/combat_rework/<run-id>/`. It does not commit, push, deploy, or install dependencies.
- Public main-branch Web deployments restore the six approved game-use PNGs from the protected repository Actions secret `ARKANOID_DROP_TEXTURES` before import. `node tools/restore_drop_assets.mjs --restore` verifies each approved SHA-256 and size; the secret must never be committed or printed. The main deployment checks the isolated exported PCK and refuses to deploy missing textures. Pull requests do not receive the private payload and do not deploy. `tools/verify_drop_deployment.ps1` reproduces the tracked-source checkout, checks the old published PCK, restores and tests the release pack, and observes both sprites falling in an isolated browser session. Its explicit `-Publish` option additionally requires an authenticated GitHub CLI, registers the encrypted secret, commits only the deployment repair, and verifies CI and the live browser. No raw asset files enter public Git.
- An interrupted matrix can be resumed with `-QaRetryFrom <passing-core-run-id> -ResumeBalance` and optionally `-ResumeRowsFrom <checkpoint-run-id>`. `-ParallelJobs 0` chooses a bounded worker count from physical cores and available memory; an explicit positive number fixes the count (default 1). Only the parent writes result JSON; every worker executes the unchanged full production simulation and keeps its own log. `tools/accelerate_drop_economy.ps1` preserves a validated checkpoint before switching a specifically identified serial process to parallel execution. Do not reuse rows after gameplay changes.
- The balance matrix compares five independent zero-coin stage policies. Nonzero-growth fixtures are explicit inputs; the four purchase policies spend only earned coins through legal skill-tree commands during combat. Fixed center aim, no manual casts/temporary upgrades. This is not a human-play or cumulative-campaign prediction. Raw JSON and stage/policy percentiles require actual successful runs.

## Campaign V2
Edit only `docs/arkanoid_campaign.json` and include that source in Git before CI.
For a manual Web export, first run
`godot --headless --path . --script res://tools/generate_campaign.gd`
then import and export using the Web preset. The ignored data/campaign copy is
generated from validated source bytes. For isolated pack checks place a copy
of the original next to check_pack.gd as source.json.

## Campaign V3 — active development candidate (not production-accepted)

- The default game launch selects V3 through [active_campaign.json](data/campaign/active_campaign.json) (`version: 3`).
  Replace/edit [arkanoid_campaign_v3.gameplay.json](docs/arkanoid_campaign_v3.gameplay.json)
  to change the active V3 content; it uses [arkanoid_campaign_v3.schema.json](docs/arkanoid_campaign_v3.schema.json).
  The example JSON is a validation fixture, not the active campaign. Current
  content retains its fixture profile; activation is not full acceptance.
- Local default launch (Godot 4.7.2): `godot --path .`.
  For the preserved V2 path, use `godot --path . -- --campaign-v2` or change
  the selector version to 2. An explicit V3 data override remains supported:
  `godot --path . -- --campaign-v3-data=res://docs/arkanoid_campaign_v3.gameplay.json`.
  The shared guide reference remains `arkanoid_campaign_v3.candidate.json`.
  V3 namespaces progress/settings by JSON SHA-256; modifying the data selects
  a separate candidate save. V2 progress is not overwritten.
- Before Web export, run the existing `godot --headless --path . --script res://tools/generate_campaign.gd`
  command to refresh the packed V2/V3 JSON and schema copies from the source.
  The game and monster guide read the same selector.
- Default Native Guide (V3 Live):
  `godot --path . res://tests/ui/monster_guide.tscn`.
  Use `--monster-guide-v2` for the preserved V2 Guide, or
  `--monster-guide-v3-data=res://docs/arkanoid_campaign_v3.candidate.json`
  to explicitly override the V3 data. Add `--monster-guide-replay-dir=<directory>`
  for complete matching MGR3 replay files.
- Web Guide uses the exact same V3 JSON and complete MGR3 recordings for all
  16 stages by default. CI regenerates recordings through each actual boss
  entry when source/JSON/schema changes; validates the recorded source hash;
  and embeds them under `scenes/debug/replays_v3/`. V2 replay files are not
  compatible. Regenerating the full recordings can take substantial time.
  Live browser functional verification is separate from the waived speed
  acceptance; the 120-second performance criterion is not claimed as PASS.
- Candidate source/compiler and acceptance: [content manifest](docs/ARKANOID_CAMPAIGN_V3_CONTENT_MANIFEST.md),
  [acceptance report](docs/ARKANOID_CAMPAIGN_V3_ACCEPTANCE_REPORT.md).
  Check the report and exact run logs before claiming any full PASS. Native
  smoke, isolated Web export, JSON-only fixture tests, and natural full-duration
  play are distinct checks. The user requested default activation and deployment;
  this does not mean the full V3 acceptance criteria passed.
- Current implementation revision: `v3_design_candidate_5` (49 enemies,
  16 maps, 10 formations, 975 planned events). Member speed/delay, timed
  movement, formation reform, and learning admission/action tracking are
  JSON-driven. The latest Godot 4.7.2 functional smoke checks passed;
  additional performance checks were waived by the user. Full acceptance,
  natural event admission, and final balance/Web/Guide verification remain
  separate from implementation and have not been declared complete.


## PixelFX battle visuals and density experiments

Default campaign selection, damage, cooldowns and progression are unchanged
except for incoming-direction knockback. The live BattleScreen renders actual
player/enemy cores, trails, damage and status feedback, and death remnants.
The PixelFX source is pinned; see assets/fx/pixelfx/SOURCE.md and catalog.json.

The two explicit V3 fixtures have separate save namespaces and are not
production balance approvals:

```powershell
godot --path . -- --campaign-v3-data=res://docs/arkanoid_campaign_v3.fx_cap_only.candidate.json
godot --path . -- --campaign-v3-data=res://docs/arkanoid_campaign_v3.fx_density.candidate.json
```

Cap-only changes the reserved projectile cap. Density additionally references
new fan attacks and an experimental S16 boss/guard sequence. General fans
conserve nominal damage per volley; S16 divides nominal cycle damage across
waves and scales it by the configured period ratio. Actual wall damage,
interception and effective attack cadence are not guaranteed equivalent. The
manifest records experimental values and hashes.
The original candidate and active selector are never overwritten by the
generator. Offline builds: `node tools/build_pixel_fx.mjs` and
`node tools/build_fx_density.mjs`. Narrow local QA:
`powershell -NoProfile -ExecutionPolicy Bypass -File tools/verify_pixel_fx.ps1`.
