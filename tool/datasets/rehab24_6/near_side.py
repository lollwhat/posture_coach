"""Near side of each side-view REHAB24-6 recording, from the mocap toes
(sprint module D6, D50).

The app measures the near-side knee in a side view, so module D6 needs each
lunge recording's near side. It cannot come from the MediaPipe landmarks (the
side-view plausibility check is what D6 tests on them) and the mocap 2D
joints have no depth. It comes from the facing direction instead
(pre-registration section 8, amendment of 8 Dec on the D6 gate): the toes
point the way the person faces, so in each frame the facing is the sign of
the mean over both feet of (toe base x - foot x) in the mocap 2D joints. A
person facing image right shows the camera their right side; the videos are
not mirrored (module D3). The recording's near side is the majority over the
frames of its labelled, kept reps (the mocap fixture's reps), and the share
of frames that agree is written next to it. Tuning subjects only, unless
--held-out <exercise> is given: then only that exercise's held-out side-view
recordings, written to their own file, for an E module's held-out run (module
E1, pre-registration section 8, amendment of 8 Dec on held-out near sides).
Run --held-out only after the exercise's thresholds are committed.

It only reads from and writes to ~/Desktop/fyp-external-data/ (outside the
repository): the mocap fixtures written by convert.py and the dataset's 30 fps
2D joints. Output: rehab24-6/fixtures/near_side.csv, read by
packages/coach_core/tool/datasets/rehab24_6/domain_gap.dart; with
--held-out <exercise>, rehab24-6/fixtures/near_side_held_out_<exercise>.csv.

Usage (from the repository root, with the D1 environment):
  ~/Desktop/fyp-external-data/venv/bin/python -I \\
      tool/datasets/rehab24_6/near_side.py [--held-out squat]
Tests (synthetic input, no dataset files; not in CI):
  python3 -I tool/datasets/rehab24_6/test_near_side.py

Dataset: Cernek, Sedmidubsky, Budikova, REHAB24-6: Physical Therapy Dataset
for Analyzing Pose Estimation Methods, SISAP 2024 (doi
10.1007/978-3-031-75823-2_2; data doi 10.5281/zenodo.13305826), CC BY-NC 4.0.
"""
from __future__ import annotations

import csv
import json
import math
import re
import sys
from pathlib import Path

DATASET = Path.home() / "Desktop" / "fyp-external-data" / "rehab24-6"
MOCAP = DATASET / "fixtures" / "mocap"
OUT = DATASET / "fixtures" / "near_side.csv"

# Rows of the dataset's joints_names.txt.
LEFT_FOOT, LEFT_TOE = 18, 19
RIGHT_FOOT, RIGHT_TOE = 23, 24

_OFFSET = re.compile(r"holds npy row i \+ (-?\d+)")
_CAMERA = re.compile(r"Camera(\d+)")


def frame_facing(row) -> int | None:
    """+1 facing image right, -1 facing image left, None if unknown.

    [row] is one frame of the 2D joints: a sequence of (x, y) per joint row.
    """
    dx = []
    for foot, toe in ((LEFT_FOOT, LEFT_TOE), (RIGHT_FOOT, RIGHT_TOE)):
        fx, tx = float(row[foot][0]), float(row[toe][0])
        if math.isfinite(fx) and math.isfinite(tx):
            dx.append(tx - fx)
    if not dx:
        return None
    mean = sum(dx) / len(dx)
    if mean > 0:
        return 1
    if mean < 0:
        return -1
    return None


def near_side(facings: list[int | None]) -> tuple[str | None, int, int]:
    """(near side, frames that agree with it, frames with a facing).

    Facing image right shows the camera the right side. A tie, or no frame
    with a facing, gives no near side.
    """
    right = sum(1 for f in facings if f == 1)
    left = sum(1 for f in facings if f == -1)
    known = right + left
    if right > left:
        return "right", right, known
    if left > right:
        return "left", left, known
    return None, 0, known


def wanted(fixture: dict, held_out_exercise: str | None = None) -> bool:
    """Tuning-subject side-view fixtures only (module D6 measures tuning
    subjects only, pre-registration section 5). With [held_out_exercise],
    held-out side-view fixtures of that exercise only (module E1)."""
    h = fixture["header"]
    if h["cameraView"] != "side":
        return False
    if held_out_exercise is None:
        return h["dataset"]["set"] == "tuning"
    return (h["dataset"]["set"] == "held-out"
            and h["exercise"] == held_out_exercise)


def parse_args(argv: list[str]) -> str | None:
    """The --held-out exercise, or None for the tuning run."""
    if not argv:
        return None
    if len(argv) == 2 and argv[0] == "--held-out" and argv[1] in ("squat",):
        return argv[1]
    raise SystemExit("usage: near_side.py [--held-out squat]")


def out_path(held_out_exercise: str | None) -> Path:
    if held_out_exercise is None:
        return OUT
    return OUT.with_name(f"near_side_held_out_{held_out_exercise}.csv")


def rep_frame_indices(fixture: dict) -> list[int]:
    """0-based video frames inside the fixture's labelled reps."""
    reps = fixture["labels"]["reps"]
    return [
        i for i, f in enumerate(fixture["frames"])
        if any(r["startUs"] <= f["timestampUs"] <= r["endUs"] for r in reps)
    ]


def joints_path(fixture: dict) -> Path:
    d = fixture["header"]["dataset"]
    cam = _CAMERA.search(d["sourceCamera"]).group(1)
    ex = {"split_squat": 5, "squat": 6}[fixture["header"]["exercise"]]
    return (DATASET / "2d_joints" / f"Ex{ex}"
            / f"{d['recordingId']}-c{cam}-30fps.npy")


def main(argv: list[str]) -> int:
    held_out = parse_args(argv)
    import numpy as np  # D1 environment only

    out = out_path(held_out)
    if held_out is not None:
        print(f"held-out run for {held_out}: run only after its thresholds "
              "are committed (pre-registration section 8)")
    rows_out = []
    for path in sorted(MOCAP.glob("*.json")):
        fixture = json.loads(path.read_text())
        if not wanted(fixture, held_out):
            continue
        d = fixture["header"]["dataset"]
        offset = int(_OFFSET.search(d["landmarkSource"]).group(1))
        joints = np.load(joints_path(fixture))
        frames = rep_frame_indices(fixture)
        facings = [frame_facing(joints[i + offset]) for i in frames
                   if 0 <= i + offset < len(joints)]
        side, agree, known = near_side(facings)
        rows_out.append({
            "fixture": path.stem,
            "recording": d["recordingId"],
            "exercise": fixture["header"]["exercise"],
            "set": d["set"],
            "near_side": side or "",
            "frames_with_facing": known,
            "share_agree": f"{agree / known:.4f}" if known else "",
        })
        print(f"{path.stem}: near side {side}, {agree}/{known} frames agree")
    if not rows_out:
        print("no matching side-view fixtures; nothing written")
        return 1
    with out.open("w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows_out[0]))
        w.writeheader()
        w.writerows(rows_out)
    print(f"wrote {out} ({len(rows_out)} recordings)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
