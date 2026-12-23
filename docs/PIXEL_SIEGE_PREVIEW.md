# Pixel Siege — experimental visual branch

![Representative pixel siege concept — not an engine screenshot](pixel_siege_preview.svg)

This is an **original static art-direction illustration**, not an engine capture. It illustrates the stepped terrain, stonework, limited palette, and projectile contrast; illustrative enemy sprites and UI positions do not reproduce the game exactly.

## Implemented in this branch

- Actual world raster: 512 × 288 with nearest-neighbor presentation; logical 1024 × 576 coordinates retained for input and HUD.
- Original terrain, stone patches, castle masonry, roof variants and banners generated from four seasonal palettes, while preserving the existing world bounds and stone toggle.
- Pixel-square aim dots and afterimages, compact projectile cores, raster-scaled effect sizes, and adjusted world damage labels.
- Existing monster artwork, gameplay rules, collision, balance and HUD remain unchanged.

**Verification:** source/diff inspection only. No engine run, tests, export, live screenshot, or Pages deployment was performed. The main branch and its Pages workflow remain unchanged.
