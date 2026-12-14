# Fast balance simulator (exploration only)

Run from the Arkanoid repository with Node.js (ES modules, no dependencies):

    node .\balance_lab\fast_sim.mjs audit --count 2000

Commands: `validate` (historical grouped cross-validation and benchmark), `search` (deterministic proposal search), `predict --stage 16 --tier 7 --policy P0 --patch <file>`. Default `--limit 0` loads all available completed historical ranked and focus reports; a positive limit restricts the sample for smoke tests.

Architecture:
- fast_sim_core.mjs: exact approved spawn request schedule expansion, cohort/row-flow approximation at 1-second granularity, skill scalar evaluation and estimated damage/defense; neighbor interpolation and regularized local regression from observed engine rows.
- fast_sim_data.mjs: baseline identity, stage/enemy snapshot consistency, completed historical report checks, duplicate patch exclusion. Original evidence is not re-executed.
- fast_sim_search.mjs: fixed-seed, bounded parameter perturbations from overall and focus leaders. Only previously explored numeric parameter fields. No rule edits, no product writes.
- fast_sim.mjs: CLI, invariant checks, grouped validation, timing, search results.

Reports: build/legion/balance_lab/fast-sim/validation.json and search.json. These are NOT official acceptance reports and must not be mixed with engine result caches. Prediction is context-specific (stage/tier/policy), not seed-specific. Unknown contexts return untrained; model uncertainty and neighbor distance must be considered. The raw cohort simulator does NOT reproduce actual collisions, exact strict-row admission, enemy abilities, spatial effects, enhanced entry or last-packet admission exactly. Its row-flow coefficients are heuristic. The calibrated outputs estimate historical outcomes and cannot certify full entry or victory. Do not count a predicted win as a real win.

Cross-validation holds out all records of one patch group, not an independent fresh engine holdout. It measures historical predictive error, not official correctness. Exact matching features can have distinct real outcomes. Out-of-domain predictions are exploratory only. No game source or official verification code is modified by this tool. The existing 20/120/128/738 engine gates and manual/economy QA remain separate.

The source baseline must match the historical catalog. If the product changes, rebuild training evidence and revalidate before using the model. Do not resume the old tuning worker concurrently with product changes. This simulator never stops or starts Godot and never commits or pushes Git.

Audit v2 additionally checks SHA-256 of critical source files against each historical report (including each clone's skill definitions with roundoff-only tolerance). It reports patch-group CV, equal-feature-excluded CV and a joint recent-round historical holdout. Recent-round extrapolation can be much worse than ordinary CV; a 100% ST13 loss-classification result is not evidence of a learned winning condition. Search excludes model-equivalent inputs when detected and selects a diverse shortlist by distinct predicted outcomes. No predicted candidate is certified. The diagnostics report whether either model predicts the two bottleneck targets simultaneously.

## Mechanism model and request audit

    node .\balance_lab\fast_sim.mjs mechanism --count 2000

The geometry-informed model expands exact requested counts into approximate strict-role rows, applies seasonal size/speed/HP/range scalars and population caps, and models cannon request eligibility, separate main/auxiliary/active damage, approximate row clearance, ranged threat, shield and repair. Its numerical coefficients are fitted by a 48-combination grid on ST13/P0 and ST16/P0 only. Each historical holdout refits on training groups only. It is not exact spatial physics; the three best fitted parameter sets are reported as sensitivity ranges, not confidence intervals.

Critical defect found: count.base=2 plus rank 3 × count.growth=1 requests five balls; battle_runtime.gd rejects counts outside 1..4. Existing historical patches remain readable but contribute zero main DPS when invalid. All new candidates must pass count eligibility at every recommended tier. The generator restores original count parameters when needed and includes isolated count-only repair probes. It also explores measured-in-model slowest row species speed within the existing 0.6–1.75x bounds. Model-based row profile is an optimistic approximation, not a proof of an engine bound. No old worker or game rules are changed.

Mechanism output: build/legion/balance_lab/fast-sim/mechanism-validation.json, mechanism-search.json, mechanism-proposals.json and individual .patch.json files for actual Godot review. Never apply these directly to product or count them as a verified win. All final gates still require independent engine evidence. 
