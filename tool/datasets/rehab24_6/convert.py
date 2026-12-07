"""REHAB24-6 to landmark fixtures (sprint module D3, D50).

Turns the REHAB24-6 recordings of the exercises the app uses into the app's
landmark fixture format (D11, `docs/requirements.md` 8.2, with the optional
`dataset` header block and labelled `reps`), so `tool/evaluate.dart` and the
other Dart tools read them unchanged.

Two fixtures per kept recording:
  mediapipe/  Route B: MediaPipe Pose Landmarker (full) run in VIDEO mode on
              the camera with the view the app uses, with the real frame
              timestamps.
  mocap/      Route A (module D8): the dataset's mocap 2D joints for the same
              camera, only the joints both skeletons share.

It only reads from and writes to ~/Desktop/fyp-external-data/ (outside the
repository). Nothing is uploaded. Dataset files and fixtures derived from them
never enter the repository (D50(f)). MediaPipe is dev tooling only; it never
runs in the app.

Rules from the pre-registration (`docs/evaluation/rehab24-6-plan.md`):
  - subject split (section 2): SPLIT below;
  - exclusions per rep (section 8, amended 8 Dec): a rep is left out when no
    camera has the view the exercise needs for it (`half-profile`), or when
    the camera used rates an extra person 2 or 3; reps with
    `mocap_erroneous` are left out of the mocap fixture only. Every left-out
    rep is listed with its reason in the header and the run report.

Usage (from the repository root, with the D1 environment):
  ~/Desktop/fyp-external-data/venv/bin/python -I \\
      tool/datasets/rehab24_6/convert.py [--only PM_008] [--jobs 4]
then load every output with coach_core's reader (from packages/coach_core):
  dart run tool/datasets/rehab24_6/check_fixtures.dart \\
      ~/Desktop/fyp-external-data/rehab24-6/fixtures

Dataset: Cernek, Sedmidubsky, Budikova, REHAB24-6: Physical Therapy Dataset
for Analyzing Pose Estimation Methods, SISAP 2024 (doi
10.1007/978-3-031-75823-2_2; data doi 10.5281/zenodo.13305826), CC BY-NC 4.0.
"""
from __future__ import annotations

import argparse
import csv
import json
import math
import os
import sys
from collections import OrderedDict
from dataclasses import dataclass, field
from pathlib import Path

DATA = Path.home() / "Desktop" / "fyp-external-data"
DATASET = DATA / "rehab24-6"
MODEL = DATA / "models" / "pose_landmarker_full.task"
OUT = DATASET / "fixtures"

FORMAT_VERSION = 1
CITATION = (
    "Černek A., Sedmidubský J., Budíková P. REHAB24-6: Physical Therapy "
    "Dataset for Analyzing Pose Estimation Methods. SISAP 2024. "
    "doi 10.1007/978-3-031-75823-2_2; data doi 10.5281/zenodo.13305826"
)
LICENCE = "CC BY-NC 4.0"
# The recording dates are not published; the header's recordedAt is the
# Zenodo record's publication date.
RECORDED_AT = "2024-08-28T00:00:00.000Z"
LANDMARK_SOURCE_MEDIAPIPE = (
    "MediaPipe Pose Landmarker full (pose_landmarker_full.task, float16, "
    "model version 1), mediapipe {mp}, VIDEO mode, num_poses 1, run offline "
    "on the dataset video"
)
LANDMARK_SOURCE_MOCAP = (
    "REHAB24-6 mocap 2D joints ({cam} 30 fps .npy), the dataset's projection "
    "of the motion-capture joints into that camera; fixture frame i (0-based "
    "video frame) holds npy row i + {offset}, on the video's frame clock"
)

# Which mocap row goes with 0-based video frame i: row i + MOCAP_OFFSET. The
# 30 fps .npy files usually have one row more than the video. Chosen by the
# alignment check in align_mocap.py (see the D3 progress entry).
MOCAP_OFFSET = 0
LIKELIHOOD_MEDIAPIPE = (
    "likelihood = MediaPipe visibility; x = normalised x * image width, "
    "y = normalised y * image height, z = MediaPipe z * image width (same "
    "scale as x, as ML Kit's z); a frame with no pose has no landmarks"
)
LIKELIHOOD_MOCAP = (
    "likelihood = 1 for every mocap joint with finite x and y; joints with "
    "a non-finite value are left out of that frame; z = 0 (no depth)"
)

# Pre-registration section 2 (committed 8 Dec 2026, before any conversion).
SPLIT = {
    **{p: "tuning" for p in (1, 2, 3, 5, 6)},
    **{p: "held-out" for p in (4, 7, 8, 9, 10)},
}

# Dataset exercise -> (app exercise id it stands in for, view the app uses).
# Ex1 (arm abduction) is not used. Ex5 (lunge) stands in for the split squat
# (`docs/content/external-reference-data.md` 2.2; modules D6, D7).
EXERCISES = {
    "2": ("w_to_v_raise", "front"),
    "3": ("push_up", "front"),
    "4": ("hip_abduction", "front"),
    "5": ("split_squat", "side"),
    "6": ("squat", "side"),
}

# The app's Joint enum, in order (packages/coach_core/lib/pose/joint.dart).
# MediaPipe Pose's 33 landmarks come in the same order with the same meaning.
JOINTS = [
    "nose", "leftEyeInner", "leftEye", "leftEyeOuter", "rightEyeInner",
    "rightEye", "rightEyeOuter", "leftEar", "rightEar", "leftMouth",
    "rightMouth", "leftShoulder", "rightShoulder", "leftElbow", "rightElbow",
    "leftWrist", "rightWrist", "leftPinky", "rightPinky", "leftIndex",
    "rightIndex", "leftThumb", "rightThumb", "leftHip", "rightHip",
    "leftKnee", "rightKnee", "leftAnkle", "rightAnkle", "leftHeel",
    "rightHeel", "leftFootIndex", "rightFootIndex",
]

# App joint -> mocap joint (raw/joints_names.txt), for the joints both
# skeletons share. In the mocap skeleton "Arm" is the shoulder joint,
# "ForeArm" the elbow, "Hand" the wrist, "UpLeg" the hip, "Leg" the knee and
# "Foot" the ankle. Mocap joint centres sit inside the body, while pose
# landmarks are estimated from the surface (external-reference-data.md 1).
MOCAP_JOINTS = OrderedDict([
    ("leftShoulder", "LeftArm"), ("rightShoulder", "RightArm"),
    ("leftElbow", "LeftForeArm"), ("rightElbow", "RightForeArm"),
    ("leftWrist", "LeftHand"), ("rightWrist", "RightHand"),
    ("leftHip", "LeftUpLeg"), ("rightHip", "RightUpLeg"),
    ("leftKnee", "LeftLeg"), ("rightKnee", "RightLeg"),
    ("leftAnkle", "LeftFoot"), ("rightAnkle", "RightFoot"),
])

HALF_PROFILE = "no camera has the {view} view for this rep (half-profile)"
EXTRA_PERSON = "extra person rated {n} in {cam} (pre-registration section 8)"
MOCAP_ERROR = "mocap_erroneous set (module D8 only)"


# ---------------------------------------------------------------- planning


@dataclass
class Rep:
    repetition: int
    first_frame: int
    last_frame: int
    correct: bool
    orientation: str
    extra17: int
    extra18: int
    mocap_erroneous: bool


@dataclass
class Plan:
    """One fixture pair to write: a recording seen from one camera."""

    video_id: str
    exercise_id: str
    person: int
    subtype: str | None
    lights_on: bool
    camera: str  # "Camera17" or "Camera18"
    reps: list[Rep]  # labelled reps, in order
    excluded: list[tuple[int, str]] = field(default_factory=list)
    mocap_excluded: list[tuple[int, str]] = field(default_factory=list)

    @property
    def exercise(self) -> str:
        return EXERCISES[self.exercise_id][0]

    @property
    def view(self) -> str:
        return EXERCISES[self.exercise_id][1]

    @property
    def set(self) -> str:
        return SPLIT[self.person]

    @property
    def cam_short(self) -> str:
        return "c17" if self.camera == "Camera17" else "c18"

    @property
    def video_path(self) -> Path:
        suffix = "-transposed" if self.camera == "Camera18" else ""
        return (DATASET / "videos" / f"Ex{self.exercise_id}"
                / f"{self.video_id}-{self.camera}-30fps{suffix}.mp4")

    @property
    def joints_path(self) -> Path:
        return (DATASET / "2d_joints" / f"Ex{self.exercise_id}"
                / f"{self.video_id}-{self.cam_short}-30fps.npy")

    def file_stem(self) -> str:
        return f"{self.exercise}_{self.view}_rehab24-6_{self.video_id}_{self.cam_short}"


def camera_for(orientation: str, view: str) -> str | None:
    """The camera that films the person from [view], given the person's
    orientation towards camera 17 (Segmentation.txt: camera 18 is placed
    orthogonally, so front <-> side swap between them)."""
    if orientation == "half-profile":
        return None
    if orientation not in ("front", "profile"):
        raise ValueError(f"unknown cam17_orientation {orientation!r}")
    cam17_view = "front" if orientation == "front" else "side"
    return "Camera17" if cam17_view == view else "Camera18"


def read_segmentation(path: Path) -> list[dict[str, str]]:
    with open(path, newline="") as f:
        return list(csv.DictReader(f, delimiter=";"))


def plan(rows: list[dict[str, str]]) -> tuple[list[Plan], list[tuple[str, str]]]:
    """Fixtures to write, and recordings left out entirely (with reason).

    Per recording, each rep is assigned the camera with the needed view.
    A recording whose in-view reps use both cameras gives one plan per
    camera; the other camera's reps are then excluded from each.
    """
    by_video: OrderedDict[str, list[dict[str, str]]] = OrderedDict()
    for r in rows:
        if r["exercise_id"] in EXERCISES:
            by_video.setdefault(r["video_id"], []).append(r)

    plans: list[Plan] = []
    dropped: list[tuple[str, str]] = []
    for vid, rs in by_video.items():
        rs.sort(key=lambda r: int(r["repetition_number"]))
        first = rs[0]
        for key in ("exercise_id", "person_id", "exercise_subtype", "lights_on"):
            if len({r[key] for r in rs}) != 1:
                raise ValueError(f"{vid}: {key} varies within the recording")
        ex = first["exercise_id"]
        view = EXERCISES[ex][1]
        reps = [
            Rep(
                repetition=int(r["repetition_number"]),
                first_frame=int(r["first_frame"]),
                last_frame=int(r["last_frame"]),
                correct=r["correctness"] == "1",
                orientation=r["cam17_orientation"],
                extra17=int(r["extra_person_in_cam17"]),
                extra18=int(r["extra_person_in_cam18"]),
                mocap_erroneous=r["mocap_erroneous"] == "1",
            )
            for r in rs
        ]
        cams = [camera_for(r.orientation, view) for r in reps]
        used = sorted({c for c in cams if c is not None})
        if not used:
            dropped.append((vid, HALF_PROFILE.format(view=view) + " for every rep"))
            continue
        for cam in used:
            p = Plan(
                video_id=vid,
                exercise_id=ex,
                person=int(first["person_id"]),
                subtype=first["exercise_subtype"] or None,
                lights_on=first["lights_on"] == "1",
                camera=cam,
                reps=[],
            )
            for rep, c in zip(reps, cams):
                if c is None:
                    p.excluded.append((rep.repetition, HALF_PROFILE.format(view=view)))
                    continue
                if c != cam:
                    p.excluded.append((rep.repetition, f"this rep's {view} view is on {c}"))
                    continue
                extra = rep.extra17 if cam == "Camera17" else rep.extra18
                if extra >= 2:
                    p.excluded.append((rep.repetition, EXTRA_PERSON.format(n=extra, cam=cam)))
                    continue
                p.reps.append(rep)
                if rep.mocap_erroneous:
                    p.mocap_excluded.append((rep.repetition, MOCAP_ERROR))
            if p.reps:
                plans.append(p)
            else:
                dropped.append((f"{vid} {cam}", "every rep excluded: "
                                + "; ".join(sorted({why for _, why in p.excluded}))))
    return plans, dropped


# ------------------------------------------------------------ fixture JSON


def frame_times_us(pos_msec: list[float]) -> list[int]:
    """Frame timestamps in microseconds, strictly increasing from >= 0.

    Video decoders occasionally repeat a timestamp; such a frame is moved
    1 us after the previous one (as the D1 smoke run did), never dropped.
    """
    out: list[int] = []
    for ms in pos_msec:
        us = max(0, round(ms * 1000))
        if out and us <= out[-1]:
            us = out[-1] + 1
        out.append(us)
    return out


def script_for(p: Plan) -> dict:
    """The dataset's labels as a recording script: runs of correct and
    incorrect reps in order, `incorrect` as the fault name (D50(d): the
    dataset does not say which mistake was made)."""
    segments: list[dict] = []
    for rep in p.reps:
        fault = None if rep.correct else "incorrect"
        if segments and segments[-1]["fault"] == fault:
            segments[-1]["reps"] += 1
        else:
            segments.append({
                "reps": 1,
                "fault": fault,
                "instruction": "Dataset label: correct." if fault is None
                else "Dataset label: incorrect (mistake suggested by a "
                     "physiotherapist, not named in the dataset).",
            })
    return {
        "id": f"rehab24_6_ex{p.exercise_id}_{p.view}",
        "exercise": p.exercise,
        "cameraView": p.view,
        "title": f"REHAB24-6 Ex{p.exercise_id}, {p.view} view, dataset labels",
        "setup": "Public dataset recording; reps and labels from Segmentation.csv.",
        "segments": segments,
    }


def labelled_reps(p: Plan, times: list[int],
                  skip: set[int] = frozenset()) -> tuple[list[dict], list[str]]:
    """Reps on the frame clock, and notes on any rep clamped to the video.

    Segmentation.csv frame numbers are 1-based: the smallest first_frame is 1,
    and some last_frame values equal the video's frame count. A last frame
    one past the end of the frames read (PM_117a rep 9) is clamped to the
    last frame, with a note; anything further out is an error.
    """
    out, notes = [], []
    for rep in p.reps:
        if rep.repetition in skip:
            continue
        first, last = rep.first_frame - 1, rep.last_frame - 1
        if last == len(times) and first < last:
            notes.append(
                f"Rep {rep.repetition}'s last frame ({rep.last_frame}) is one "
                f"past the {len(times)} frames read; its end is the last frame.")
            last = len(times) - 1
        if first < 0 or last >= len(times) or first > last:
            raise ValueError(
                f"{p.video_id} rep {rep.repetition}: frames {rep.first_frame}-"
                f"{rep.last_frame} outside the {len(times)} frames read")
        out.append({
            "repetition": rep.repetition,
            "startUs": times[first],
            "endUs": times[last],
            "correct": rep.correct,
        })
    return out, notes


def header(p: Plan, *, width: int, height: int, source: str, mapping: str,
           joint_mapping: dict[str, str], excluded: list[tuple[int, str]],
           route: str, rep_count: int, extra_notes: list[str] = ()) -> dict:
    notes = (
        f"REHAB24-6 {p.video_id}, {p.camera}, person {p.person}, "
        f"{p.set} set (pre-registration D50). {route}. "
        f"Lights {'on' if p.lights_on else 'off'}. Rep frame numbers in "
        "Segmentation.csv are 1-based video frames. "
        f"{rep_count} labelled reps; excluded reps are listed in dataset.excludedReps."
        + "".join(f" {n}" for n in extra_notes)
    )
    return {
        "exercise": p.exercise,
        "cameraView": p.view,
        "camera": "external",
        "device": f"REHAB24-6 {p.camera} (fixed room camera)",
        "os": "n/a",
        "recordedAt": RECORDED_AT,
        "subject": f"rehab24-6:{p.person}",
        "imageWidth": width,
        "imageHeight": height,
        "notes": notes,
        "dataset": {
            "name": "REHAB24-6",
            "citation": CITATION,
            "licence": LICENCE,
            "recordingId": p.video_id,
            "sourceCamera": p.camera,
            "set": p.set,
            "landmarkSource": source,
            "likelihoodMapping": mapping,
            "exerciseSubtype": p.subtype,
            "jointMapping": joint_mapping,
            "excludedReps": [{"repetition": n, "reason": why}
                             for n, why in sorted(excluded)],
        },
    }


def encode(fixture_header: dict, script: dict, reps: list[dict], frames: list[dict]) -> str:
    """The layout PoseFixture.encode() writes: header and labels indented,
    one frame per line."""
    def nested(v) -> str:
        return json.dumps(v, indent=2, ensure_ascii=False).replace("\n", "\n  ")
    labels = {"script": script, "markerTimestampsUs": [], "reps": reps}
    lines = [
        "{",
        f'  "formatVersion": {FORMAT_VERSION},',
        f'  "header": {nested(fixture_header)},',
        f'  "labels": {nested(labels)},',
    ]
    if not frames:
        lines.append('  "frames": []')
    else:
        lines.append('  "frames": [')
        body = [f"    {json.dumps(f, separators=(',', ':'))}" for f in frames]
        lines.append(",\n".join(body))
        lines.append("  ]")
    lines.append("}")
    return "\n".join(lines) + "\n"


def landmark_frame(t_us: int, width: int, height: int,
                   points: list[tuple[float, float, float, float]] | None) -> dict:
    """A PoseFrame from MediaPipe's normalised (x, y, z, visibility), in
    Joint order, or no landmarks when there is no pose."""
    lms = {}
    if points:
        if len(points) != len(JOINTS):
            raise ValueError(f"expected {len(JOINTS)} landmarks, got {len(points)}")
        for name, (x, y, z, vis) in zip(JOINTS, points):
            lms[name] = {"x": x * width, "y": y * height, "z": z * width,
                         "likelihood": min(1.0, max(0.0, vis))}
    return {"timestampUs": t_us, "imageWidth": width, "imageHeight": height,
            "landmarks": lms}


def mocap_frame(t_us: int, width: int, height: int, joints_xy, names: list[str]) -> dict:
    index = {n: i for i, n in enumerate(names)}
    lms = {}
    for app, mocap in MOCAP_JOINTS.items():
        x, y = (float(v) for v in joints_xy[index[mocap]])
        if math.isfinite(x) and math.isfinite(y):
            lms[app] = {"x": x, "y": y, "z": 0.0, "likelihood": 1.0}
    return {"timestampUs": t_us, "imageWidth": width, "imageHeight": height,
            "landmarks": lms}


def stats(frames: list[dict]) -> tuple[int, float, float]:
    """Frames, share with a pose, mean likelihood over posed frames' landmarks."""
    posed = [f for f in frames if f["landmarks"]]
    lik = [l["likelihood"] for f in posed for l in f["landmarks"].values()]
    return (len(frames), len(posed) / len(frames) if frames else 0.0,
            sum(lik) / len(lik) if lik else 0.0)


# ----------------------------------------------------------- dataset run


def read_joint_names() -> list[str]:
    names = []
    for line in (DATASET / "raw" / "joints_names.txt").read_text().splitlines():
        if ":" in line:
            names.append(line.split(":", 1)[1].strip())
    return names


def convert(p: Plan) -> dict:
    """Runs MediaPipe and writes both fixtures for one plan. Returns its
    report row."""
    import cv2  # dev environment only (D1)
    import mediapipe as mp
    import numpy as np
    from mediapipe.tasks import python as mp_python
    from mediapipe.tasks.python import vision

    options = vision.PoseLandmarkerOptions(
        base_options=mp_python.BaseOptions(model_asset_path=str(MODEL)),
        running_mode=vision.RunningMode.VIDEO,
        num_poses=1,
    )
    cap = cv2.VideoCapture(str(p.video_path))
    if not cap.isOpened():
        raise FileNotFoundError(p.video_path)
    width = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH))
    height = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))
    pos, points = [], []
    last_ts = -1
    with vision.PoseLandmarker.create_from_options(options) as landmarker:
        while True:
            ok, bgr = cap.read()
            if not ok:
                break
            ms = cap.get(cv2.CAP_PROP_POS_MSEC)
            pos.append(ms)
            ts = int(ms)
            if ts <= last_ts:  # VIDEO mode needs strictly increasing ms
                ts = last_ts + 1
            last_ts = ts
            image = mp.Image(image_format=mp.ImageFormat.SRGB,
                             data=cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB))
            result = landmarker.detect_for_video(image, ts)
            points.append([(l.x, l.y, l.z, l.visibility if l.visibility is not None else 0.0)
                           for l in result.pose_landmarks[0]]
                          if result.pose_landmarks else None)
    cap.release()
    times = frame_times_us(pos)

    mp_frames = [landmark_frame(t, width, height, pt) for t, pt in zip(times, points)]
    mp_reps, mp_notes = labelled_reps(p, times)
    mp_header = header(
        p, width=width, height=height,
        source=LANDMARK_SOURCE_MEDIAPIPE.format(mp=mp.__version__),
        mapping=LIKELIHOOD_MEDIAPIPE, joint_mapping={},
        excluded=p.excluded, route="Route B: MediaPipe landmarks",
        rep_count=len(mp_reps), extra_notes=mp_notes)
    mp_text = encode(mp_header, script_for(p), mp_reps, mp_frames)

    # Route A: the video's frame clock; video frame i holds mocap row
    # i + MOCAP_OFFSET.
    names = read_joint_names()
    joints = np.load(p.joints_path)
    n = max(0, min(len(times), len(joints) - MOCAP_OFFSET))
    mocap_frames = [mocap_frame(times[i], width, height, joints[i + MOCAP_OFFSET], names)
                    for i in range(n)]
    skip = {r for r, _ in p.mocap_excluded}
    mocap_plan = Plan(**{**p.__dict__, "reps": [r for r in p.reps if r.repetition not in skip]})
    mocap_text = None
    if mocap_plan.reps:
        mocap_reps, mocap_notes = labelled_reps(mocap_plan, times[:n])
        mocap_header = header(
            p, width=width, height=height,
            source=LANDMARK_SOURCE_MOCAP.format(cam=p.cam_short, offset=MOCAP_OFFSET),
            mapping=LIKELIHOOD_MOCAP, joint_mapping=dict(MOCAP_JOINTS),
            excluded=p.excluded + p.mocap_excluded,
            route="Route A: mocap 2D joints, for module D8 only",
            rep_count=len(mocap_reps), extra_notes=mocap_notes)
        mocap_text = encode(mocap_header, script_for(mocap_plan), mocap_reps, mocap_frames)

    stem = p.file_stem()
    (OUT / "mediapipe").mkdir(parents=True, exist_ok=True)
    (OUT / "mocap").mkdir(parents=True, exist_ok=True)
    (OUT / "mediapipe" / f"{stem}.json").write_text(mp_text, encoding="utf-8")
    if mocap_text:
        (OUT / "mocap" / f"{stem}.json").write_text(mocap_text, encoding="utf-8")

    frames, posed, lik = stats(mp_frames)
    return {
        "fixture": stem, "recording": p.video_id, "exercise": p.exercise,
        "view": p.view, "camera": p.camera, "person": p.person, "set": p.set,
        "video_frames": frames, "pose_share": round(posed, 4),
        "mean_likelihood": round(lik, 4), "mocap_frames": n,
        "reps_labelled": len(p.reps), "reps_excluded": len(p.excluded),
        "mocap_reps_excluded": len(p.mocap_excluded),
        "mocap_written": bool(mocap_text), "error": "",
    }


def convert_or_report(p: Plan) -> dict:
    """[convert], with a failure reported as a row instead of ending the run."""
    try:
        return convert(p)
    except Exception as e:  # noqa: BLE001 - reported per recording, run continues
        return {"fixture": p.file_stem(), "recording": p.video_id,
                "exercise": p.exercise, "view": p.view, "camera": p.camera,
                "person": p.person, "set": p.set,
                "error": f"{type(e).__name__}: {e}"}


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--only", nargs="*", help="video ids to convert (default: all)")
    ap.add_argument("--jobs", type=int, default=1)
    ap.add_argument("--plan-only", action="store_true",
                    help="print the plan and exclusions, run nothing")
    args = ap.parse_args(argv)

    plans, dropped = plan(read_segmentation(DATASET / "raw" / "Segmentation.csv"))
    if args.only:
        plans = [p for p in plans if p.video_id in set(args.only)]
    for p in plans:
        print(f"{p.file_stem()}: {p.set}, {len(p.reps)} reps, "
              f"{len(p.excluded)} excluded")
    for vid, why in dropped:
        print(f"left out: {vid}: {why}")
    if args.plan_only:
        return 0

    if args.jobs > 1:
        from multiprocessing import Pool
        with Pool(args.jobs) as pool:
            rows = pool.map(convert_or_report, plans)
    else:
        rows = [convert_or_report(p) for p in plans]

    OUT.mkdir(parents=True, exist_ok=True)
    partial = "_partial" if args.only else ""
    report = OUT / f"run_report{partial}.csv"
    fields = ["fixture", "recording", "exercise", "view", "camera", "person",
              "set", "video_frames", "pose_share", "mean_likelihood",
              "mocap_frames", "reps_labelled", "reps_excluded",
              "mocap_reps_excluded", "mocap_written", "error"]
    with open(report, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields)
        w.writeheader()
        w.writerows(rows)
    with open(OUT / f"excluded{partial}.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["fixture_or_recording", "repetition", "reason"])
        for vid, why in dropped:
            w.writerow([vid, "all", why])
        for p in plans:
            for n, why in p.excluded + p.mocap_excluded:
                w.writerow([p.file_stem(), n, why])
    failed = [r for r in rows if r["error"]]
    for r in failed:
        print(f"FAILED {r['fixture']}: {r['error']}")
    print(f"wrote {len(rows) - len(failed)} of {len(rows)} fixture pairs to "
          f"{OUT}; report {report}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
