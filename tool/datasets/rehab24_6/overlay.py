"""Hand check for sprint module D3: draws a converted fixture's landmarks on
the matching video frame, so a person can look at them.

Writes JPEGs to ~/Desktop/fyp-external-data/rehab24-6/checks/ only: they show
the dataset's video (faces included) and never enter the repository or the
report (D50(f)).

Usage (D1 environment):
  ~/Desktop/fyp-external-data/venv/bin/python -I overlay.py <mediapipe fixture.json> [rep]

Draws the frame in the middle of the given labelled rep (default: the first).
Anatomical left is red, right is blue, the middle green; MediaPipe landmarks
are filled circles, mocap joints (from the matching mocap fixture, if any)
are rings.
"""
import json
import sys
from pathlib import Path

import cv2

sys.path.insert(0, str(Path(__file__).resolve().parent))
import convert as c  # noqa: E402

CHECKS = c.DATASET / "checks"


def colour(name):
    if name.startswith("left"):
        return (0, 0, 255)
    if name.startswith("right"):
        return (255, 0, 0)
    return (0, 200, 0)


def main(path, rep_index=0):
    fx = json.loads(Path(path).read_text(encoding="utf-8"))
    d = fx["header"]["dataset"]
    rep = fx["labels"]["reps"][rep_index]
    mid = (rep["startUs"] + rep["endUs"]) // 2
    i = min(range(len(fx["frames"])), key=lambda k: abs(fx["frames"][k]["timestampUs"] - mid))
    frame = fx["frames"][i]

    ex = Path(path).name.split("_rehab24-6_")[0]
    exercise_id = next(k for k, (app, view) in c.EXERCISES.items() if f"{app}_{view}" == ex)
    suffix = "-transposed" if d["sourceCamera"] == "Camera18" else ""
    video = (c.DATASET / "videos" / f"Ex{exercise_id}"
             / f"{d['recordingId']}-{d['sourceCamera']}-30fps{suffix}.mp4")
    cap = cv2.VideoCapture(str(video))
    cap.set(cv2.CAP_PROP_POS_FRAMES, i)
    ok, img = cap.read()
    if not ok:
        raise SystemExit(f"cannot read frame {i} of {video}")

    for name, l in frame["landmarks"].items():
        if l["likelihood"] >= 0.5:
            cv2.circle(img, (int(l["x"]), int(l["y"])), 7, colour(name), -1)
    mocap = Path(path).parent.parent / "mocap" / Path(path).name
    if mocap.exists():
        mf = json.loads(mocap.read_text(encoding="utf-8"))["frames"]
        if i < len(mf):
            for name, l in mf[i]["landmarks"].items():
                cv2.circle(img, (int(l["x"]), int(l["y"])), 14, colour(name), 3)
    CHECKS.mkdir(parents=True, exist_ok=True)
    out = CHECKS / f"{Path(path).stem}_rep{rep['repetition']}_frame{i}.jpg"
    cv2.imwrite(str(out), cv2.resize(img, None, fx=0.4, fy=0.4))
    print(out)


if __name__ == "__main__":
    main(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 0)
