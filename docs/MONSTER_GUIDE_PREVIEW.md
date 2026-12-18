# Monster guide (temporary debug scene)

Run with Godot 4.7.2 from the project root:

```sh
godot --path . res://tests/ui/monster_guide.tscn
godot --headless --path . res://tests/ui/monster_guide.tscn -- --monster-guide-smoke
```

Select any stage, set playback speed (0.25x–32x), pause, advance one 60 Hz simulation tick, restart, or hide/show the toolbar with H. The original battlefield is rendered at 1024×576; no enemy sprites, stage schedule, movement or attacks are copied. The seed is fixed at zero for repeatable comparison. The wall accepts damage without dying; normal stage expiry remains active. No normal save, campaign, player attacks or rewards are used. At demanding stages a CPU-limited browser or PC may run slower than the selected speed.

The existing CombatWorld, stage profile, CombatView and battlefield environment are reused. New monster behavior added to those shared components will be displayed after rebuilding the viewer. Separate animations that bypass shared simulation/rendering or use real-clock timers need explicit integration.

The debug scene is excluded from the product Web preset. CI builds a separate Web export with the debug scene as its entry point, and includes it under `monster-guide/` in the main Pages deployment. The production game entry point is unchanged. Published URL after successful deployment: https://xcliming-svg.github.io/arkanoid/monster-guide/.

In the guide only, enemies advance to the actual wall collision line. Attack-capable enemies use their existing windup and one attack action, then exit without kill rewards; support-only enemies exit without damage. The normal campaign retains its original attack range and repeated attacks.

Web export filenames include the commit ID to prevent stale executable or PCK caching. The control strip displays the build ID and cumulative exits; `MONSTER_GUIDE_FIRST_EXIT` identifies the first real wall exit. The stage 1 smoke test compares every disappeared unit ID against the wall-exit and damage-event increments.

Playback supports 0.25x, 0.5x, 1x, 2x, 4x, 8x, 16x and 32x. The per-frame fixed-tick budget is 96; remaining ticks carry forward, so overloaded hardware may run slower than the selected speed rather than skip simulation. Native smoke exercises the frame loop at 16x and 32x; browser acceptance runs at 32x.

Viewer-only performance controls: 60/30/15 FPS snapshot/render limit, Shadows (default off), Stones, and measured actual speed, render FPS, simulation CPU ms per 100 ticks, render preparation CPU ms/frame, and pending simulation seconds. The original renderer is invoked without changing its source. The scheduler uses a monotonic clock, a 256-tick / 18 ms per-frame simulation budget, and retains backlog under normal foreground overload; suspended-tab elapsed gaps beyond 250 ms are intentionally ignored. Speed changes clear prior speed backlog. Native and Web QA exercise the controls; browser QA runs at 32x, 15 FPS, shadows off. No measured improvement is asserted until benchmark results exist.

Replay mode (default on Web): every deployment records all 16 stages at 15 snapshots/s from the original 60 Hz simulation, seed 0 and the guide's wall-exit rule. Complete production snapshots are grouped into Zstandard-compressed 2-second chunks; stage files are fetched only on selection and one chunk is decoded at a time. Playback uses the existing CombatView with a guide-only Combat subclass supplying the recorded state; no live battle ticks are run in replay mode. Live remains selectable for exact 60 Hz step inspection. Replay single-step advances one recorded frame (4 ticks); brief events between samples can be missed. Build-versioned replay files are generated, not committed; native generation and both browser modes are checked before deployment.

Bounded replay generation: stage 1 has 180 seconds of recording CPU wall time, other stages 60 seconds each (four parallel processes). On budget expiry the recorder finalizes the valid captured prefix and writes its actual duration in the header; the viewer reports Rec seconds and stops on the final recorded frame rather than claiming the stage completed. Live remains available for the entire stage. Actual generated coverage is reported per stage by CI. Full-stage generation previously exceeded the 90-minute workflow limit.

Reliability change: all 16 bounded replay files are embedded in the isolated guide PCK (not the game PCK), eliminating the separate HTTP replay request. The battlefield is painted before replay initialization; missing/invalid data falls back to Live. A third browser check observes the default 1x / 30 FPS startup without overriding its settings. This trades a larger initial download for simpler reliable playback.

Full-stage reliability: partial recordings are no longer accepted. Each stage is recorded on its own runner (16-way matrix, cached by source/recorder hash), and the build requires all 16 complete artifacts. Pack smoke decodes each final snapshot and requires the original stage duration and survived outcome. CI records progress every 60 simulated seconds. A timed-out stage fails the build rather than publishing an early-stop replay. Live remains available. The 5-hour per-stage recording ceiling is an operational limit, not a guarantee of runtime.

## Campaign V2 integration (2026-12-18)

The historical V1 recording notes above are retained as history. V2 has a timed normal phase, then a boss battle that ends only on boss defeat or castle destruction. The guide wall is invulnerable and there are no player attacks, so there is no finite natural boss victory time. A complete V2 replay therefore includes every scheduled normal-phase tick through the exact boss-entry snapshot (all 16 stages, seed zero, 15 snapshots/s); it does not fabricate a victory or truncate a normal phase. Live continues into the real open-ended boss fight; observer-only wall exits apply exclusively to ordinary combat, with no kills, drops or split rewards. The replay format/cache version has been bumped, and the validator requires the correct living boss at `boss_at_tick`, a running world and matching duration. In the guide, the displayed normal duration is the time to boss entry, not a victory timer. Production victory, economy, and collision behavior are unchanged.
