"""Compare fresh, complete environment capture sets; never reuse old evidence."""
import argparse
import csv
import itertools
import json
from pathlib import Path

import numpy as np
from PIL import Image
from bake_battlefield_environment import sites, geometry

SEASONS = ("spring", "summer", "autumn", "winter")
PILLARS = (5, 2, 8, 3, 6)
STONES = ("on", "off")
LAYERS = ("final", "ground", "ground_stones", "cast", "contact", "castle", "band")
BACK = np.array([12, 14, 20], dtype=np.int16)
WEB = dict(zip(SEASONS, (0.00001, 0.00001, 0.0075, 0.0022)))


def names(modes):
    return {"-".join(map(str, k)) + ".png"
            for k in itertools.product(SEASONS, PILLARS, STONES, modes, LAYERS)}


def read(path):
    with Image.open(path) as image:
        return np.asarray(image.convert("RGB"), dtype=np.int16)


def bbox(mask):
    y, x = np.where(mask)
    return None if not len(x) else (int(x.min()), int(y.min()), int(x.max()), int(y.max()))


def validate_set(folder, expected, extra=()):
    actual = {p.name for p in folder.glob("*.png")}
    if actual != expected | set(extra):
        raise ValueError(f"{folder}: missing={sorted(expected-actual)} unexpected={sorted(actual-expected-set(extra))}")


def main():
    p = argparse.ArgumentParser()
    for key in ("native", "reference", "html", "web", "output"):
        p.add_argument("--" + key, type=Path, required=True)
    p.add_argument("--approved-cross-engine-policy", action="store_true",
                   help="Apply approved separate HTML screen diagnostics; retain raw metrics")
    a = p.parse_args()
    all_names = names(("world", "view"))
    validate_set(a.native, all_names, ("cast-union.png", "contact-union.png"))
    validate_set(a.reference, all_names)
    validate_set(a.html, all_names)
    validate_set(a.web, names(("view",)))
    a.output.mkdir()
    failures = []
    raw_exceedances = []
    diagnostic_exceedances = []
    rows = []
    # Keep both raw comparison measurements unchanged. Quantify disagreements
    # between the two read-only references themselves, independently of the
    # product. If their per-pixel max-channel distance is >6, no single RGB
    # result can be within 3 of both at that pixel (triangle inequality).
    reference_rows = []
    for name in sorted(all_names):
        left, right = read(a.reference / name), read(a.html / name)
        if left.shape != right.shape:
            raise ValueError(f"reference disagreement/{name}: invalid dimensions")
        peak = np.abs(left-right).max(axis=2)
        n = int(peak.size)
        above3 = int(np.count_nonzero(peak > 3))
        above6 = int(np.count_nonzero(peak > 6))
        per_reference_budget = int(0.00012*n)
        reference_rows.append([name,n,above3,above3/n,above6,above6/n,
                               per_reference_budget,2*per_reference_budget,
                               "INCOMPATIBLE" if above6 > 2*per_reference_budget else "NOT_PROVEN"])
    with (a.output/"reference_disagreement.csv").open("w",newline="",encoding="utf8") as f:
        writer = csv.writer(f)
        writer.writerow(["key","pixels","over3","over3_ratio","over6","over6_ratio",
                         "native_budget_each","combined_native_budget","simultaneous_native_limit"])
        writer.writerows(reference_rows)
    for source, target, ref, modes in (
        ("godot-native", a.native, a.reference, ("world", "view")),
        ("html-native", a.native, a.html, ("world", "view")),
        ("html-web", a.web, a.html, ("view",)),
        ("native-web", a.web, a.native, ("view",)),
    ):
        output = a.output / source
        output.mkdir()
        for name in sorted(names(modes)):
            season, pillar, stone, mode, layer = name[:-4].split("-")
            expected = (1024, 576) if mode == "view" else geometry(season)[:2]
            left, right = read(ref / name), read(target / name)
            if left.shape != right.shape or left.shape[:2] != expected[::-1]:
                raise ValueError(f"{source}/{name}: invalid dimensions")
            diff = np.abs(left-right)
            maximum = diff.max(axis=2)
            bad = int(np.count_nonzero(maximum > 3))
            limit = WEB[season] if target == a.web else 0.00012
            roi = "full"
            good_roi = True
            if layer in ("castle", "band"):
                b1, b2 = bbox(np.any(left != BACK, axis=2)), bbox(np.any(right != BACK, axis=2))
                good_roi = b1 is not None and b2 is not None and max(abs(x-y) for x,y in zip(b1,b2)) <= 1
                roi = f"silhouette:{b1}/{b2}"
                if layer == "castle" and mode == "world":
                    w, h, top, bottom = geometry(season)
                    for center in (32,288,736,992):
                        x = round(center*w/1024)
                        r1 = left[top-36:top, max(0,x-16):x+17]
                        r2 = right[top-36:top, max(0,x-16):x+17]
                        b1 = bbox(np.any(r1 != BACK,axis=2))
                        b2 = bbox(np.any(r2 != BACK,axis=2))
                        good_roi &= b1 is not None and b2 is not None and max(abs(x-y) for x,y in zip(b1,b2)) <= 1
            raw_passed = bad/maximum.size <= limit and good_roi
            key = source+"/"+name
            if not raw_passed:
                raw_exceedances.append(key)
            # User-approved 2026-12-15: HTML screen rasterization is a separate
            # diagnostic, since the unmodified references disagree. Native
            # world pixels, all ROI/geometry, both Godot comparisons, and
            # stone-region checks remain mandatory with the original limits.
            # Also report residual beyond independently measured reference
            # disagreement; do not remove pixels from raw metrics or images.
            diagnostic = a.approved_cross_engine_policy and mode == "view" and source.startswith("html-")
            residual_bad = bad
            if diagnostic:
                godot_ref = read(a.reference / name)
                allowance = np.abs(left-godot_ref)
                if source == "html-web":
                    allowance += np.abs(godot_ref-read(a.native / name))
                residual_bad = int(np.count_nonzero(np.maximum(diff-allowance,0).max(axis=2)>3))
                if not raw_passed:
                    diagnostic_exceedances.append(key)
            passed = good_roi and residual_bad/maximum.size <= limit
            if not passed:
                failures.append(key)
            rows.append([source,name,*expected,float(np.mean(maximum==0)),bad,maximum.size,bad/maximum.size,float(diff.mean()),int(diff.max()),limit,roi,"PASS" if raw_passed else "FAIL",residual_bad,"HTML_SCREEN_DIAGNOSTIC" if diagnostic else "STRICT","PASS" if passed else "FAIL"])
            Image.fromarray(((left+right)//2).astype("uint8")).save(output/("overlay-"+name))
            Image.fromarray(np.minimum(diff*8,255).astype("uint8")).save(output/("diff8-"+name))
    for season,pillar in itertools.product(SEASONS,PILLARS):
        w,h,top,_ = geometry(season)
        allowed = np.zeros((h,w),dtype=bool)
        for x,y,_ in sites("pebbles",season):
            allowed[max(0,y):min(top,y+32),max(0,x):min(w,x+32)] = True
        for folder in (a.native,a.reference,a.html):
            on = read(folder/f"{season}-{pillar}-on-world-ground_stones.png")
            off = read(folder/f"{season}-{pillar}-off-world-ground_stones.png")
            changed = np.any(on!=off,axis=2)
            if not changed.any() or (changed & ~allowed).any():
                failures.append(f"pebble-region/{folder.name}/{season}/{pillar}")
    with (a.output/"metrics.csv").open("w",newline="",encoding="utf8") as f:
        writer = csv.writer(f)
        writer.writerow(["reference","key","width","height","exact_ratio","over3","pixels","over3_ratio","mean_abs_rgb","max_abs_rgb","limit","roi","raw_status","residual_over3","policy","status"])
        writer.writerows(rows)
    (a.output/"summary.json").write_text(json.dumps({
        "rows":len(rows),"failures":failures,
        "policy":"approved-cross-engine-screen-diagnostic" if a.approved_cross_engine_policy else "strict-original",
        "raw_exceedances":raw_exceedances,"diagnostic_exceedances":diagnostic_exceedances,
        "reference_incompatible":sum(r[-1]=="INCOMPATIBLE" for r in reference_rows)
    },indent=2),encoding="utf8")
    if failures:
        raise SystemExit(f"ENVIRONMENT_COMPARE_FAIL {len(failures)}")
    print(f"ARKANOID_ENVIRONMENT_COMPARE_OK rows={len(rows)}")


if __name__ == "__main__":
    main()
