# Arcade Siege — devel visual experiment, revision 2

Revision 1 (the earlier `pixel_siege_preview.svg` concept) is **retired**. It reduced resolution and substituted procedural terrain and masonry, losing original artwork. This revision restores the original 1024×576 world raster, seasonal terrain atlas, stone toggle, masonry/roof atlas, shadow geometry, original 15px projectile cores and original PixelFX sheets. The 49-enemy source sheet is unchanged.

## Screen analysis

Existing S01/S05/S09/S13 native captures show long, low-detail fields with a dominant terrain pixel of respectively #9f9b73, #788b60, #967653 and #a4afb5. The enemy atlas is dark and the solid cyan blockade line reads like a debug guide. The strategy is to improve hierarchy, not delete details or reduce resolution.

## Changes

- Original ground pixels receive seasonal color grading, pixel-stepped center lighting and cooler side shadows. Stones, grass, cracks and snow remain visible; there is no artificial obstacle or changed collision.
- Original castle art receives a warm/cool stone grade and small hand-authored crimson/gold standards placed on the wall.
- Original monster sheet gets a cached presentation-only light pass: slightly brighter details and top/left rim pixels; alpha, shapes, source sheet, shadows and corpses preserved.
- Blockade and shield are clearly differentiated, with the same simulation coordinates. Main player ball receives a small visual minimum size; HP strip and stage badge become more legible. Existing approved UI assets retained.

Gameplay, timing, hit boxes, input, campaign and original art files are unchanged. Build/import/export and static source review only; no native play, browser play or new screenshot test. The previous SVG illustration is historical and does not represent revision 2.
