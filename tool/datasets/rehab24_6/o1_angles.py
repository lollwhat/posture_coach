"""O1 angle accuracy against motion capture (sprint module D8, NF-3, D50).

Compares 2D joint angles from MediaPipe landmarks (Route B fixtures) with
angles from the REHAB24-6 motion-capture joints:

  A  MediaPipe 2D  vs  mocap 2D (the dataset's projection of the mocap joints
     into the same camera; the O1 figure, judged against NF-3)
  B  MediaPipe 2D  vs  mocap 3D (what a 2D camera view gives against the
     true 3D angle)
  C  mocap 2D      vs  mocap 3D (the error from projecting alone: no pose
     estimation involved)

Joints: knee (hip-knee-ankle) on lunges and squats, side view, near side as
the headline and far side beside it; elbow (shoulder-elbow-wrist) on Arm VW
and push-ups, front view, both arms. Pass/fail is NF-3's provisional 10 deg
on each joint's pooled mean absolute error in comparison A.

Method (agreed with the developer, 8 Dec 2026):
  - all 10 subjects (D8 tunes nothing); --set tuning limits it to the tuning
    subjects for module D6;
  - only frames inside labelled reps of the mocap fixture (so excluded reps,
    including mocap_erroneous ones, are left out);
  - near side per recording from the camera position, found by fitting a
    projection matrix (DLT) from the 3D mocap joints to the dataset's 2D
    projection of them, cross-checked with MediaPipe's z;
  - the app's likelihood threshold (PoseFrame.defaultMinLikelihood, 0.5,
    itself a placeholder) on MediaPipe landmarks; none on mocap;
  - raw per-frame angles, no smoothing;
  - frame alignment sensitivity: mocap rows shifted by -1 and +1 frame.

Reads only from ~/Desktop/fyp-external-data/rehab24-6/ and writes only there
(a per-recording CSV). Prints the summary tables as Markdown for
docs/evaluation/o1-rehab24-6.md. Nothing derived from the dataset enters the
repository except summary numbers (D50(f)).

Usage (from the repository root, with the D1 environment):
  ~/Desktop/fyp-external-data/venv/bin/python -I \\
      tool/datasets/rehab24_6/o1_angles.py [--set all|tuning|held-out]

Dataset: Černek, Sedmidubský, Budíková, REHAB24-6: Physical Therapy Dataset
for Analyzing Pose Estimation Methods, SISAP 2024 (doi
10.1007/978-3-031-75823-2_2; data doi 10.5281/zenodo.13305826), CC BY-NC 4.0.
"""
from __future__ import annotations

import argparse
import csv
import json
import math
import statistics
import sys
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import convert as c  # noqa: E402

FIXTURES = c.OUT
# PoseFrame.defaultMinLikelihood in packages/coach_core/lib/pose/pose_frame.dart.
# TODO(threshold): source needed (a placeholder in the app too).
MIN_LIKELIHOOD = 0.5
NF3_LIMIT_DEG = 10.0  # NF-3, provisional
SHIFTS = (-1, 0, 1)

# Joint -> (exercises, view, the three app joints per side, without the
# left/right prefix).
JOINTS = {
    "knee": (("split_squat", "squat"), "side", ("Hip", "Knee", "Ankle")),
    "elbow": (("w_to_v_raise", "push_up"), "front", ("Shoulder", "Elbow", "Wrist")),
}
EXERCISE_NAMES = {
    "split_squat": "Lunge (Ex5)", "squat": "Squat (Ex6)",
    "w_to_v_raise": "Arm VW (Ex2)", "push_up": "Push-up (Ex3)",
}
COMPARISONS = {
    "A": "MediaPipe 2D vs mocap 2D",
    "B": "MediaPipe 2D vs mocap 3D",
    "C": "mocap 2D vs mocap 3D",
}


# ----------------------------------------------------------------- geometry


def joint_angle(a, vertex, b) -> float | None:
    """Interior angle at [vertex] in degrees [0, 180], a straight limb 180.

    A copy of coach_core's jointAngle (lib/geometry/geometry.dart), extended
    to any number of coordinates so it also serves the 3D mocap angle. None
    when a point is missing or non-finite, or a segment has zero length.
    """
    if a is None or vertex is None or b is None:
        return None
    v1 = [p - q for p, q in zip(a, vertex)]
    v2 = [p - q for p, q in zip(b, vertex)]
    if not all(math.isfinite(v) for v in v1 + v2):
        return None
    n1 = math.sqrt(sum(v * v for v in v1))
    n2 = math.sqrt(sum(v * v for v in v2))
    if n1 == 0 or n2 == 0:
        return None
    cos = sum(p * q for p, q in zip(v1, v2)) / (n1 * n2)
    return math.degrees(math.acos(max(-1.0, min(1.0, cos))))


def fit_projection(xyz: np.ndarray, uv: np.ndarray) -> np.ndarray:
    """3x4 camera matrix P with uv ~ P [xyz 1], by the normalised DLT."""
    ok = np.isfinite(xyz).all(axis=1) & np.isfinite(uv).all(axis=1)
    xyz, uv = xyz[ok], uv[ok]
    if len(xyz) < 6:
        raise ValueError("fit_projection: fewer than 6 points")
    m3, s3 = xyz.mean(axis=0), xyz.std() or 1.0
    m2, s2 = uv.mean(axis=0), uv.std() or 1.0
    t3 = np.diag([1 / s3] * 3 + [1.0])
    t3[:3, 3] = -m3 / s3
    t2 = np.diag([1 / s2] * 2 + [1.0])
    t2[:2, 2] = -m2 / s2
    X = (t3 @ np.c_[xyz, np.ones(len(xyz))].T).T
    U = (t2 @ np.c_[uv, np.ones(len(uv))].T).T
    rows = []
    for (x, y, z, w), (u, v, _) in zip(X, U):
        rows.append([x, y, z, w, 0, 0, 0, 0, -u * x, -u * y, -u * z, -u * w])
        rows.append([0, 0, 0, 0, x, y, z, w, -v * x, -v * y, -v * z, -v * w])
    _, _, vt = np.linalg.svd(np.asarray(rows), full_matrices=False)
    p = vt[-1].reshape(3, 4)
    return np.linalg.inv(t2) @ p @ t3


def project(p: np.ndarray, xyz: np.ndarray) -> np.ndarray:
    h = (p @ np.c_[xyz, np.ones(len(xyz))].T).T
    return h[:, :2] / h[:, 2:3]


def camera_centre(p: np.ndarray) -> np.ndarray:
    """The point P maps to zero: the camera's position in mocap space."""
    _, _, vt = np.linalg.svd(p)
    h = vt[-1]
    return h[:3] / h[3]


# ---------------------------------------------------------------- statistics


@dataclass
class Diffs:
    """Signed per-frame differences (first minus second), with subjects."""

    values: list[float] = field(default_factory=list)
    subjects: list[str] = field(default_factory=list)

    def add(self, d: float, subject: str) -> None:
        self.values.append(d)
        self.subjects.append(subject)

    def extend(self, other: "Diffs") -> None:
        self.values += other.values
        self.subjects += other.subjects


def summarise(d: Diffs) -> dict | None:
    if not d.values:
        return None
    signed = d.values
    absd = [abs(v) for v in signed]
    bias = statistics.fmean(signed)
    sd_signed = statistics.stdev(signed) if len(signed) > 1 else 0.0
    per_subject: dict[str, list[float]] = {}
    for v, s in zip(absd, d.subjects):
        per_subject.setdefault(s, []).append(v)
    subject_mae = [statistics.fmean(v) for v in per_subject.values()]
    return {
        "n": len(signed),
        "subjects": len(per_subject),
        "mae": statistics.fmean(absd),
        "sd": statistics.stdev(absd) if len(absd) > 1 else 0.0,
        "median": statistics.median(absd),
        "p95": float(np.percentile(absd, 95)),
        "bias": bias,
        "loa_low": bias - 1.96 * sd_signed,
        "loa_high": bias + 1.96 * sd_signed,
        "subject_mae_min": min(subject_mae),
        "subject_mae_max": max(subject_mae),
    }


# --------------------------------------------------------------- recordings


def in_rep_frames(frames: list[dict], reps: list[dict]) -> list[int]:
    """Indices of frames whose timestamp lies inside a labelled rep."""
    return [i for i, f in enumerate(frames)
            if any(r["startUs"] <= f["timestampUs"] <= r["endUs"] for r in reps)]


def mp_point(frame: dict, joint: str):
    """MediaPipe landmark as (x, y), or None when the app could not use it."""
    l = frame["landmarks"].get(joint)
    if not l or not (l["likelihood"] >= MIN_LIKELIHOOD):
        return None
    if not (math.isfinite(l["x"]) and math.isfinite(l["y"])):
        return None
    return (l["x"], l["y"])


def near_side(centre: np.ndarray, xyz: np.ndarray, rows: list[int],
              index: dict[str, int]) -> tuple[str, float]:
    """"left" or "right": the hip nearer the camera centre on most of [rows],
    with the share of rows that agree."""
    left = right = 0
    for i in rows:
        dl = np.linalg.norm(xyz[i, index["LeftUpLeg"]] - centre)
        dr = np.linalg.norm(xyz[i, index["RightUpLeg"]] - centre)
        if not (math.isfinite(dl) and math.isfinite(dr)):
            continue
        if dl < dr:
            left += 1
        else:
            right += 1
    total = left + right
    if total == 0:
        raise ValueError("near_side: no finite hip rows")
    return ("left", left / total) if left >= right else ("right", right / total)


def mediapipe_near_side(frames: list[dict], rows: list[int]) -> str | None:
    """Near side from MediaPipe z (smaller z is nearer), mean over hips,
    knees and ankles; the cross-check for the DLT answer."""
    sums = {"left": [], "right": []}
    for i in rows:
        for side in sums:
            for j in ("Hip", "Knee", "Ankle"):
                l = frames[i]["landmarks"].get(side + j)
                if l and math.isfinite(l.get("z", math.nan)):
                    sums[side].append(l["z"])
    if not sums["left"] or not sums["right"]:
        return None
    return "left" if statistics.fmean(sums["left"]) < statistics.fmean(sums["right"]) else "right"


def is_swap(mp_near, mp_far, mo_near, mo_far) -> bool:
    """True when both MediaPipe labels lie nearer the other side's mocap
    joint than their own: the left/right labels are crossed."""
    return (math.dist(mp_near, mo_far) < math.dist(mp_near, mo_near)
            and math.dist(mp_far, mo_near) < math.dist(mp_far, mo_far))


def compare(mp_frames, uv, xyz, rows, apps, mo_idx, offset, subject):
    """Per-frame comparisons A, B and C for one joint on one side.

    Frame i is compared with mocap row i + [offset] (in 2D [uv] and 3D [xyz]).
    [apps] names the MediaPipe landmarks (proximal, vertex, distal) and
    [mo_idx] the same joints' mocap columns. Differences are first minus
    second: A = MediaPipe 2D - mocap 2D, B = MediaPipe 2D - mocap 3D,
    C = mocap 2D - mocap 3D. Also returns [frames with a mocap 2D angle,
    of those, frames MediaPipe could not measure].
    """
    diffs = {comp: Diffs() for comp in COMPARISONS}
    drop = [0, 0]
    for i in rows:
        r = i + offset
        if not 0 <= r < len(uv):
            continue
        m2 = joint_angle(*(tuple(uv[r, k]) for k in mo_idx))
        m3 = joint_angle(*(tuple(xyz[r, k]) for k in mo_idx))
        e2 = joint_angle(*(mp_point(mp_frames[i], a) for a in apps))
        if m2 is not None:
            drop[0] += 1
            drop[1] += e2 is None
        if e2 is not None and m2 is not None:
            diffs["A"].add(e2 - m2, subject)
        if e2 is not None and m3 is not None:
            diffs["B"].add(e2 - m3, subject)
        if m2 is not None and m3 is not None:
            diffs["C"].add(m2 - m3, subject)
    return diffs, drop


def swap_check(mp_frames, uv, rows, near, far, mo_idx, knees, offset, subject):
    """Likely leg label swaps on the near knee: (frames with both MediaPipe
    knees measurable, frames with crossed labels, comparison A on the frames
    without crossed labels). [knees] = (near, far) mocap knee columns."""
    k_near, k_far = knees
    apps = [near + p for p in JOINTS["knee"][2]]
    checked = swapped_n = 0
    unswapped = Diffs()
    for i in rows:
        r = i + offset
        if not 0 <= r < len(uv):
            continue
        knee = mp_point(mp_frames[i], near + "Knee")
        other = mp_point(mp_frames[i], far + "Knee")
        if knee is None or other is None or not np.isfinite(uv[r, [k_near, k_far]]).all():
            continue
        checked += 1
        swapped = is_swap(knee, other, uv[r, k_near], uv[r, k_far])
        swapped_n += swapped
        e2 = joint_angle(*(mp_point(mp_frames[i], a) for a in apps))
        m2 = joint_angle(*(tuple(uv[r, k]) for k in mo_idx))
        if not swapped and e2 is not None and m2 is not None:
            unswapped.add(e2 - m2, subject)
    return checked, swapped_n, unswapped


@dataclass
class Recording:
    stem: str
    recording: str
    exercise: str
    subject: str
    set: str
    frames_in_reps: int = 0
    near: str | None = None
    near_share: float | None = None
    near_mediapipe: str | None = None
    reprojection_px: float | None = None
    # (joint group, comparison, shift) -> Diffs, joint group e.g. "near"
    diffs: dict = field(default_factory=dict)
    # joint group -> [frames with mocap 2D angle, frames MediaPipe could not measure]
    dropped: dict = field(default_factory=dict)
    # Side view: [in-rep frames with both knees measurable, frames whose
    # MediaPipe knee labels are crossed (a likely left/right leg label swap)]
    swaps: list = field(default_factory=lambda: [0, 0])
    # Comparison A, near knee, on frames without such a swap.
    unswapped: Diffs = field(default_factory=Diffs)


def analyse(stem: str) -> Recording | None:
    mp_path = FIXTURES / "mediapipe" / f"{stem}.json"
    mo_path = FIXTURES / "mocap" / f"{stem}.json"
    mp = json.loads(mp_path.read_text(encoding="utf-8"))
    mo = json.loads(mo_path.read_text(encoding="utf-8"))
    h, d = mo["header"], mo["header"]["dataset"]
    exercise = h["exercise"]
    joint = next((j for j, (exs, view, _) in JOINTS.items()
                  if exercise in exs and h["cameraView"] == view), None)
    if joint is None:
        return None
    rec = Recording(stem=stem, recording=d["recordingId"], exercise=exercise,
                    subject=h["subject"], set=d["set"])
    ex_id = next(k for k, (app, view) in c.EXERCISES.items()
                 if app == exercise and view == h["cameraView"])
    cam = "c17" if d["sourceCamera"] == "Camera17" else "c18"
    uv = np.load(c.DATASET / "2d_joints" / f"Ex{ex_id}" / f"{rec.recording}-{cam}-30fps.npy")
    xyz = np.load(c.DATASET / "3d_joints" / f"Ex{ex_id}" / f"{rec.recording}-30fps.npy")[:, :, :3]
    if len(uv) != len(xyz):
        raise ValueError(f"{stem}: 2D and 3D mocap row counts differ")
    names = c.read_joint_names()
    index = {n: i for i, n in enumerate(names)}

    mp_frames, mo_frames = mp["frames"], mo["frames"]
    n = min(len(mp_frames), len(mo_frames))
    for i in range(n):
        if mp_frames[i]["timestampUs"] != mo_frames[i]["timestampUs"]:
            raise ValueError(f"{stem}: frame {i} timestamps differ between fixtures")
    rows = [i for i in in_rep_frames(mo_frames[:n], mo["labels"]["reps"])]
    rec.frames_in_reps = len(rows)
    # The mocap fixture holds npy row i + MOCAP_OFFSET for frame i: check it.
    for i in rows[:: max(1, len(rows) // 20)]:
        for app, mocap in c.MOCAP_JOINTS.items():
            l = mo_frames[i]["landmarks"].get(app)
            if l and not np.allclose((l["x"], l["y"]), uv[i + c.MOCAP_OFFSET, index[mocap]]):
                raise ValueError(f"{stem}: mocap fixture and npy disagree at frame {i}")

    sides = {"left": "left", "right": "right"}
    if joint == "knee":
        # Every 10th mocap row is plenty for 11 parameters.
        p = fit_projection(xyz[::10].reshape(-1, 3), uv[::10].reshape(-1, 2))
        proj = project(p, xyz.reshape(-1, 3))
        err = np.linalg.norm(proj - uv.reshape(-1, 2), axis=1)
        rec.reprojection_px = float(np.nanmedian(err))
        rec.near, rec.near_share = near_side(
            camera_centre(p), xyz, [i + c.MOCAP_OFFSET for i in rows], index)
        rec.near_mediapipe = mediapipe_near_side(mp_frames, rows)
        far = "right" if rec.near == "left" else "left"
        sides = {"near": rec.near, "far": far}

    parts = JOINTS[joint][2]
    for group, side in sides.items():
        apps = [side + p for p in parts]
        mo_idx = [index[c.MOCAP_JOINTS[a]] for a in apps]
        for shift in SHIFTS:
            diffs, drop = compare(mp_frames, uv, xyz, rows, apps, mo_idx,
                                  c.MOCAP_OFFSET + shift, rec.subject)
            for comp, d in diffs.items():
                rec.diffs[(group, comp, shift)] = d
            if shift == 0:
                rec.dropped[group] = drop

    if joint == "knee":
        near, far = rec.near, sides["far"]
        apps = [near + p for p in parts]
        rec.swaps[0], rec.swaps[1], rec.unswapped = swap_check(
            mp_frames, uv, rows, near, far, [index[c.MOCAP_JOINTS[a]] for a in apps],
            (index[c.MOCAP_JOINTS[near + "Knee"]], index[c.MOCAP_JOINTS[far + "Knee"]]),
            c.MOCAP_OFFSET, rec.subject)
    return rec


# ------------------------------------------------------------------- report


def fmt(s: dict | None) -> str:
    if s is None:
        return "| – | – | – | – | – | – | – | – |"
    return (f"| {s['n']} | {s['subjects']} | {s['mae']:.1f} | {s['sd']:.1f} | "
            f"{s['median']:.1f} | {s['p95']:.1f} | {s['bias']:+.1f} "
            f"({s['loa_low']:+.1f} to {s['loa_high']:+.1f}) | "
            f"{s['subject_mae_min']:.1f}–{s['subject_mae_max']:.1f} |")


HEAD = ("| Joint | Exercise | Side | Frames | Subjects | MAE | SD | Median | P95 "
        "| Bias (95% LoA) | Subject MAE range |\n"
        "| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |")


def headline_groups(joint: str) -> tuple[str, ...]:
    """The side groups NF-3 is judged on: the near knee (D15), both elbows."""
    return ("near",) if joint == "knee" else ("left", "right")


def pooled(recs, joint, exercises, groups, comp, shift) -> Diffs:
    out = Diffs()
    for r in recs:
        if r.exercise in exercises:
            for g in groups:
                if (g, comp, shift) in r.diffs:
                    out.extend(r.diffs[(g, comp, shift)])
    return out


def report(recs: list[Recording], which: str) -> str:
    lines = [f"Subjects: {which}. Recordings: {len(recs)}. "
             f"Angles in degrees; MAE = mean absolute error; SD = SD of the "
             f"absolute error; LoA = bias ± 1.96 SD of the signed difference "
             f"(first minus second); frames pooled."]
    for comp, title in COMPARISONS.items():
        lines += ["", f"### {comp}. {title}", "", HEAD]
        for joint, (exs, view, _) in JOINTS.items():
            groups = ("near", "far") if joint == "knee" else ("left", "right")
            headline = headline_groups(joint)
            for ex in exs:
                for g in groups:
                    s = summarise(pooled(recs, joint, (ex,), (g,), comp, 0))
                    lines.append(f"| {joint} | {EXERCISE_NAMES[ex]}, {view} | {g} " + fmt(s))
                if joint == "elbow":
                    s = summarise(pooled(recs, joint, (ex,), headline, comp, 0))
                    lines.append(f"| {joint} | {EXERCISE_NAMES[ex]}, {view} | both " + fmt(s))
            label = "near" if joint == "knee" else "both"
            s = summarise(pooled(recs, joint, exs, headline, comp, 0))
            lines.append(f"| **{joint}** | **pooled** | **{label}** " + fmt(s))

    lines += ["", "### NF-3 (comparison A, pooled, provisional limit "
              f"{NF3_LIMIT_DEG:.0f}°)", ""]
    for joint, (exs, _, _) in JOINTS.items():
        headline = headline_groups(joint)
        s = summarise(pooled(recs, joint, exs, headline, "A", 0))
        verdict = "–" if s is None else ("pass" if s["mae"] <= NF3_LIMIT_DEG else "fail")
        mae = "–" if s is None else f"{s['mae']:.1f}°"
        lines.append(f"- {joint}: MAE {mae} → {verdict}")

    lines += ["", "### Alignment sensitivity (MAE of the pooled headline, mocap shifted by "
              "-1, 0, +1 frame)", "",
              "| Joint | Comparison | −1 | 0 | +1 |", "| --- | --- | ---: | ---: | ---: |"]
    for joint, (exs, _, _) in JOINTS.items():
        headline = headline_groups(joint)
        for comp in ("A", "B"):
            vals = []
            for shift in SHIFTS:
                s = summarise(pooled(recs, joint, exs, headline, comp, shift))
                vals.append("–" if s is None else f"{s['mae']:.2f}")
            lines.append(f"| {joint} | {comp} | " + " | ".join(vals) + " |")

    lines += ["", "### Frames MediaPipe could not measure (a landmark below likelihood "
              f"{MIN_LIKELIHOOD}), of in-rep frames with a mocap 2D angle", "",
              "| Joint | Exercise | Side | Not measurable |", "| --- | --- | --- | ---: |"]
    for joint, (exs, _, _) in JOINTS.items():
        groups = ("near", "far") if joint == "knee" else ("left", "right")
        for ex in exs:
            for g in groups:
                tot = sum(r.dropped.get(g, [0, 0])[0] for r in recs if r.exercise == ex)
                bad = sum(r.dropped.get(g, [0, 0])[1] for r in recs if r.exercise == ex)
                share = f"{bad}/{tot} ({100 * bad / tot:.1f}%)" if tot else "–"
                lines.append(f"| {joint} | {EXERCISE_NAMES[ex]} | {g} | {share} |")

    side = [r for r in recs if r.near is not None]
    if side:
        agree = sum(r.near == r.near_mediapipe for r in side)
        lines += ["", "### Near side (side view)", "",
                  f"- Recordings: {len(side)}; DLT reprojection error, median per "
                  f"recording: {min(r.reprojection_px for r in side):.2g}–"
                  f"{max(r.reprojection_px for r in side):.2g} px.",
                  f"- Share of in-rep frames agreeing with the recording's near side: "
                  f"lowest {min(r.near_share for r in side):.3f}.",
                  f"- MediaPipe z agrees with the DLT near side on {agree} of {len(side)} "
                  f"recordings."]
        lines += ["", "### Likely leg label swaps (side view, near knee)", "",
                  "A frame counts when both MediaPipe knee labels lie nearer the other "
                  "side's mocap knee than their own (labels crossed). Only frames where "
                  "MediaPipe measures both knees.", "",
                  "| Exercise | Frames | Likely swaps | Comparison A MAE without them |",
                  "| --- | ---: | ---: | ---: |"]
        for ex in JOINTS["knee"][0]:
            rs = [r for r in side if r.exercise == ex]
            tot = sum(r.swaps[0] for r in rs)
            bad = sum(r.swaps[1] for r in rs)
            d = Diffs()
            for r in rs:
                d.extend(r.unswapped)
            s = summarise(d)
            lines.append(f"| {EXERCISE_NAMES[ex]} | {tot} | "
                         + (f"{bad} ({100 * bad / tot:.1f}%)" if tot else "–")
                         + f" | {'–' if s is None else format(s['mae'], '.1f')} |")
        for r in side:
            if r.near != r.near_mediapipe:
                lines.append(f"  - disagrees: {r.recording} ({EXERCISE_NAMES[r.exercise]}): "
                             f"DLT {r.near}, MediaPipe z {r.near_mediapipe}")
    return "\n".join(lines)


def write_csv(recs: list[Recording], path: Path) -> None:
    with open(path, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["fixture", "recording", "exercise", "subject", "set",
                    "frames_in_reps", "near", "near_share", "near_mediapipe",
                    "reprojection_px", "group", "comparison", "shift", "n",
                    "mae", "bias"])
        for r in recs:
            for (g, comp, shift), d in sorted(r.diffs.items()):
                s = summarise(d)
                w.writerow([r.stem, r.recording, r.exercise, r.subject, r.set,
                            r.frames_in_reps, r.near, r.near_share, r.near_mediapipe,
                            r.reprojection_px, g, comp, shift,
                            s["n"] if s else 0,
                            round(s["mae"], 3) if s else "",
                            round(s["bias"], 3) if s else ""])


def main(argv=None) -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--set", choices=("all", "tuning", "held-out"), default="all")
    args = ap.parse_args(argv)
    stems = sorted(p.stem for p in (FIXTURES / "mocap").glob("*.json"))
    recs = []
    for stem in stems:
        r = analyse(stem)
        if r is None:
            continue
        if args.set != "all" and r.set != args.set:
            continue
        recs.append(r)
    out = FIXTURES / f"o1_angles_{args.set}.csv"
    write_csv(recs, out)
    print(report(recs, args.set))
    print(f"\n(per-recording CSV: {out})", file=sys.stderr)


if __name__ == "__main__":
    main()
