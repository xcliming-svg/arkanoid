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
