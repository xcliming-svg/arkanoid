"""Trial-only fixed speed scaling from the measured S01 candidate.
No user settings, production data, economy, schedules, or AI policies change.
This script never promotes its result to the campaign file.
"""
import argparse
import copy
import hashlib
import json
from pathlib import Path

EXPECTED = "EBF57975B284DC298B52731ED238EFBB45820AA1A9A0C72DDDB44A393B2E22F9"
p = argparse.ArgumentParser()
p.add_argument("--source", type=Path, required=True)
p.add_argument("--output", type=Path, required=True)
p.add_argument("--manifest", type=Path, required=True)
args = p.parse_args()
raw = args.source.read_bytes()
assert hashlib.sha256(raw).hexdigest().upper() == EXPECTED, "Trial source hash"
original = json.loads(raw.decode("utf-8-sig"))
assert original["meta"]["profile"] == "fixture"
trial = copy.deepcopy(original)
stages = trial["stages"]
assert len(stages) == 16 and stages[0]["id"] == 1
first = stages[0]
first_front = trial["arena_profiles"][first["arena_profile_id"]]["stop_y_px"]
first_duration = first["normal_duration_s"]
first_speed = first["movement_base_px_s"]
assert first_speed == 2.6
summary = []
for stage in stages:
    old = stage["movement_base_px_s"]
    front = trial["arena_profiles"][stage["arena_profile_id"]]["stop_y_px"]
    duration = stage["normal_duration_s"]
    # Hypothesis: comparable dimensionless travel opportunity per normal phase.
    # Not a measured density or damage target. Sweep and review raw outcomes.
    speed = round(first_speed * front / first_front * first_duration / duration, 2)
    stage["movement_base_px_s"] = speed
    summary.append({"stage": stage["id"], "old_speed": old, "trial_speed": speed,
                    "stop_y_px": front, "normal_duration_s": duration})
proof = copy.deepcopy(trial)
for st, old in zip(proof["stages"], original["stages"]):
    st["movement_base_px_s"] = old["movement_base_px_s"]
assert proof == original, "Only stage speed can change"
assert not args.output.exists() and not args.manifest.exists()
payload = (json.dumps(trial, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
args.output.write_bytes(payload)
manifest = {"profile": "fixed_speed_trial_only", "source_sha256": EXPECTED,
            "trial_sha256": hashlib.sha256(payload).hexdigest().upper(),
            "formula": "2.6*(stage_stop_y/S01_stop_y)*(S01_duration/stage_duration)",
            "only_stage_speed_changed": True, "stages": summary, "acceptance": False}
args.manifest.write_text(json.dumps(manifest, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
print(json.dumps(manifest, ensure_ascii=False))
