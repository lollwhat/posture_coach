"""Frame alignment check for Route A (sprint module D3, for module D8).

For a converted MediaPipe fixture, compares its landmarks with the dataset's
mocap 2D joints at row offsets -2..+2 (video frame i against mocap row
i + offset), over joints moving fast inside labelled reps (mocap speed in the top
quarter for that joint), where a one-frame shift shows. The
offset with the smallest median distance is the one the mocap rows line up
with. Mocap joint centres sit inside the body, so the distance never reaches
0; only the comparison between offsets matters.

Run on tuning-set recordings only (pre-registration section 2). Prints
numbers; writes nothing.

Usage (D1 environment):
  ~/Desktop/fyp-external-data/venv/bin/python -I align_mocap.py <mediapipe fixture.json>...
"""
import json
import math
import statistics
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import convert as c  # noqa: E402

OFFSETS = range(-2, 3)
MIN_LIKELIHOOD = 0.5  # only to skip unseen points in this check; not a rule


def main(paths):
    names = c.read_joint_names()
    index = {n: i for i, n in enumerate(names)}
    for path in paths:
        fx = json.loads(Path(path).read_text(encoding="utf-8"))
        d = fx["header"]["dataset"]
        if d["set"] != "tuning":
            raise SystemExit(f"{path}: not a tuning recording")
        ex = next(k for k, (app, view) in c.EXERCISES.items()
                  if app == fx["header"]["exercise"] and view == fx["header"]["cameraView"])
        cam = "c17" if d["sourceCamera"] == "Camera17" else "c18"
        joints = np.load(c.DATASET / "2d_joints" / f"Ex{ex}"
                         / f"{d['recordingId']}-{cam}-30fps.npy")
        in_rep = [any(r["startUs"] <= f["timestampUs"] <= r["endUs"]
                      for r in fx["labels"]["reps"]) for f in fx["frames"]]
        # Fast frames per joint, from the mocap stream at offset 0.
        fast = {}
        for app, mocap in c.MOCAP_JOINTS.items():
            k = index[mocap]
            speed = {i: math.dist(joints[i][k], joints[i - 1][k])
                     for i in range(1, min(len(joints), len(fx["frames"])))
                     if in_rep[i] and np.isfinite(joints[i][k]).all()
                     and np.isfinite(joints[i - 1][k]).all()}
            if speed:
                cut = statistics.quantiles(speed.values(), n=4)[2]
                fast[app] = {i for i, v in speed.items() if v >= cut}
        result = {}
        for off in OFFSETS:
            dist = []
            for app, frames in fast.items():
                k = index[c.MOCAP_JOINTS[app]]
                for i in frames:
                    j = i + off
                    l = fx["frames"][i]["landmarks"].get(app)
                    if not l or l["likelihood"] < MIN_LIKELIHOOD or not 0 <= j < len(joints):
                        continue
                    x, y = (float(v) for v in joints[j][k])
                    if math.isfinite(x) and math.isfinite(y):
                        dist.append(math.hypot(l["x"] - x, l["y"] - y))
            result[off] = statistics.median(dist) if dist else float("nan")
        best = min(result, key=result.get)
        print(f"{Path(path).name}: median px by offset "
              + ", ".join(f"{o:+d}: {v:.1f}" for o, v in result.items())
              + f" -> best {best:+d}")


if __name__ == "__main__":
    main(sys.argv[1:])
