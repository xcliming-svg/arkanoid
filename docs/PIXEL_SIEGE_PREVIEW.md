# Arcade Siege — devel visual experiment, revision 3

The primary goal is now a visibly retro pixel-game raster rather than only color grading. The battle world uses a **384 × 216** SubViewport (14.0625% of the original 1024 × 576 pixel count), enlarged with nearest-neighbor filtering. The logical projection/input/HUD coordinates remain 1024 × 576. HUD is kept separate for readability.

- The original seasonal ground, stone, castle masonry, roof, and 49-unit sprite assets are retained, not replaced.
- Each 32 × 32 monster cell has an independent cached 16 × 16 block-pixel presentation variant occupying the original atlas coordinates. Representative occupied colors preserve brighter eyes/emblems; a limited channel ramp reinforces the chunkier look. Source alpha, image files, shadow footprint, corpse source and unit collision rectangles are not changed. Only the displayed variant's edge pixels may become blockier.
- Aim dots, trails and damage labels are calibrated to the smaller raster. Player ball has a small minimum display size; enemy projectile and collision radii remain unchanged.
- Previous seasonal lighting, original atlas composition and additive castle accents are retained. The original SVG concept is historical and does not represent this revision.

This changes rendering only. Gameplay, timing, world bounds, input, campaign, balance and original artwork remain unchanged. Very late maps render naturally smaller units; coarse sampling can reduce fine visual detail. Verification is source inspection, import and Web export/deployment only, as requested; no local launch or actual gameplay/visual QA.
