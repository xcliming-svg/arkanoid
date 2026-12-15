# Monster guide (temporary debug scene)

Run with Godot 4.7.2 from the project root:

```sh
godot --path . res://tests/ui/monster_guide.tscn
godot --headless --path . res://tests/ui/monster_guide.tscn -- --monster-guide-smoke
```

Select any stage, set playback speed (0.25x–8x), pause, advance one 60 Hz simulation tick, restart, or hide/show the toolbar with H. The original battlefield is rendered at 1024×576; no enemy sprites, stage schedule, movement or attacks are copied. The seed is fixed at zero for repeatable comparison. The wall accepts damage without dying; normal stage expiry remains active. No normal save, campaign, player attacks or rewards are used. At demanding stages a CPU-limited browser or PC may run slower than the selected speed.

The existing CombatWorld, stage profile, CombatView and battlefield environment are reused. New monster behavior added to those shared components will be displayed after rebuilding the viewer. Separate animations that bypass shared simulation/rendering or use real-clock timers need explicit integration.

The debug scene is excluded from the product Web preset. This branch is not a deployed Pages site. A separate Web export must explicitly include the debug scene and use it as the entry point. Do not replace the production Pages deployment with the viewer.
