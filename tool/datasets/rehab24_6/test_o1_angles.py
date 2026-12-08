"""Tests for o1_angles.py on synthetic input (no dataset files).

Run locally (not in CI; no Python step joins CI or the hook), with the D1
environment (needs numpy):
  ~/Desktop/fyp-external-data/venv/bin/python -I \\
      tool/datasets/rehab24_6/test_o1_angles.py
"""
import math
import sys
import unittest
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import o1_angles as o  # noqa: E402


class JointAngle(unittest.TestCase):
    """Pinned to coach_core's jointAngle (lib/geometry/geometry.dart)."""

    def test_right_angle(self):
        self.assertAlmostEqual(o.joint_angle((0, -1), (0, 0), (1, 0)), 90.0)

    def test_straight_limb_is_180(self):
        self.assertAlmostEqual(o.joint_angle((0, -2), (0, 0), (0, 3)), 180.0)

    def test_general_value(self):
        # acos(12 / 20) at the vertex between (3, 4) and (4, 0).
        self.assertAlmostEqual(o.joint_angle((3, 4), (0, 0), (4, 0)), 53.13010235415598)

    def test_image_pixels_not_normalised(self):
        # A 1920 x 1080 image: the angle is measured in pixels.
        self.assertAlmostEqual(o.joint_angle((960, 0), (960, 540), (1920, 540)), 90.0)

    def test_three_d(self):
        self.assertAlmostEqual(o.joint_angle((1, 0, 0), (0, 0, 0), (0, 0, 1)), 90.0)
        # Out of the x-y plane: 2D sees a straight-looking limb that is bent in 3D.
        a, v, b = (0, 1, 0), (0, 0, 0), (0, -1, 1)
        self.assertAlmostEqual(o.joint_angle(a, v, b), 135.0)
        self.assertAlmostEqual(o.joint_angle(a[:2], v[:2], b[:2]), 180.0)

    def test_not_measurable(self):
        self.assertIsNone(o.joint_angle(None, (0, 0), (1, 0)))
        self.assertIsNone(o.joint_angle((0, 0), (0, 0), (1, 0)))
        self.assertIsNone(o.joint_angle((math.nan, 0), (0, 0), (1, 0)))


class Projection(unittest.TestCase):
    def camera(self):
        f, cx, cy = 1400.0, 960.0, 540.0
        k = np.array([[f, 0, cx], [0, f, cy], [0, 0, 1]])
        a = math.radians(30)
        r = np.array([[math.cos(a), 0, -math.sin(a)], [0, -1, 0],
                      [math.sin(a), 0, math.cos(a)]])
        centre = np.array([-2.0, 1.2, -4.0])
        p = k @ np.c_[r, -r @ centre]
        return p, centre

    def test_recovers_camera_centre(self):
        p, centre = self.camera()
        rng = np.random.default_rng(1)
        xyz = rng.uniform([-0.5, 0, -0.5], [0.5, 1.8, 0.5], size=(200, 3))
        uv = o.project(p, xyz)
        fit = o.fit_projection(xyz, uv)
        np.testing.assert_allclose(o.camera_centre(fit), centre, atol=1e-6)
        np.testing.assert_allclose(o.project(fit, xyz), uv, atol=1e-6)

    def test_ignores_non_finite_points(self):
        p, centre = self.camera()
        rng = np.random.default_rng(2)
        xyz = rng.uniform(-0.5, 0.5, size=(50, 3))
        uv = o.project(p, xyz)
        uv[3] = np.nan
        xyz[7] = np.nan
        np.testing.assert_allclose(o.camera_centre(o.fit_projection(xyz, uv)),
                                   centre, atol=1e-6)


class NearSide(unittest.TestCase):
    index = {"LeftUpLeg": 0, "RightUpLeg": 1}

    def test_left_hip_nearer(self):
        xyz = np.array([[[0.0, 1, 0.1], [0.0, 1, -0.1]]] * 4)
        side, share = o.near_side(np.array([0.0, 1, 3]), xyz, [0, 1, 2, 3], self.index)
        self.assertEqual((side, share), ("left", 1.0))

    def test_right_hip_nearer_on_most_rows(self):
        near_right = [[0.0, 1, -0.1], [0.0, 1, 0.1]]
        near_left = [[0.0, 1, 0.1], [0.0, 1, -0.1]]
        xyz = np.array([near_right, near_right, near_right, near_left])
        side, share = o.near_side(np.array([0.0, 1, 3]), xyz, [0, 1, 2, 3], self.index)
        self.assertEqual((side, share), ("right", 0.75))

    def test_mediapipe_z(self):
        def lm(z):
            return {"x": 0, "y": 0, "z": z, "likelihood": 1}
        frames = [{"landmarks": {
            "leftHip": lm(-0.3), "leftKnee": lm(-0.2), "leftAnkle": lm(-0.1),
            "rightHip": lm(0.1), "rightKnee": lm(0.2), "rightAnkle": lm(0.3)}}]
        self.assertEqual(o.mediapipe_near_side(frames, [0]), "left")


class Frames(unittest.TestCase):
    def test_in_rep_bounds_inclusive(self):
        frames = [{"timestampUs": t} for t in (0, 100, 200, 300, 400)]
        reps = [{"startUs": 100, "endUs": 200}, {"startUs": 400, "endUs": 400}]
        self.assertEqual(o.in_rep_frames(frames, reps), [1, 2, 4])

    def test_likelihood_threshold_as_the_app(self):
        def frame(lik):
            return {"landmarks": {"leftKnee": {"x": 1.0, "y": 2.0, "likelihood": lik}}}
        self.assertEqual(o.mp_point(frame(0.5), "leftKnee"), (1.0, 2.0))
        self.assertIsNone(o.mp_point(frame(0.49), "leftKnee"))
        self.assertIsNone(o.mp_point(frame(math.nan), "leftKnee"))
        self.assertIsNone(o.mp_point({"landmarks": {}}, "leftKnee"))


class Swap(unittest.TestCase):
    def test_crossed_labels(self):
        self.assertTrue(o.is_swap((10, 0), (0, 0), (0, 0), (10, 0)))

    def test_one_label_off_is_not_a_swap(self):
        # The near label drifted towards the far knee; the far label did not.
        self.assertFalse(o.is_swap((7, 0), (10, 0), (0, 0), (10, 0)))

    def test_correct_labels(self):
        self.assertFalse(o.is_swap((1, 0), (9, 0), (0, 0), (10, 0)))


class Summary(unittest.TestCase):
    def test_numbers(self):
        d = o.Diffs()
        for v, s in ((1.0, "a"), (-1.0, "a"), (3.0, "b"), (-5.0, "b")):
            d.add(v, s)
        s = o.summarise(d)
        self.assertEqual((s["n"], s["subjects"]), (4, 2))
        self.assertAlmostEqual(s["mae"], 2.5)
        self.assertAlmostEqual(s["median"], 2.0)
        self.assertAlmostEqual(s["bias"], -0.5)
        sd = np.std([1, -1, 3, -5], ddof=1)
        self.assertAlmostEqual(s["loa_low"], -0.5 - 1.96 * sd)
        self.assertAlmostEqual(s["loa_high"], -0.5 + 1.96 * sd)
        self.assertAlmostEqual(s["subject_mae_min"], 1.0)
        self.assertAlmostEqual(s["subject_mae_max"], 4.0)

    def test_empty(self):
        self.assertIsNone(o.summarise(o.Diffs()))


def triple(angle_deg, scale=100.0):
    """(proximal, vertex, distal) 2D points with the given interior angle."""
    t = math.radians(angle_deg)
    return [(0.0, -scale), (0.0, 0.0), (-scale * math.sin(t), -scale * math.cos(t))]


def mp_frame(points, names, likelihood=1.0):
    return {"landmarks": {n: {"x": x, "y": y, "z": 0.0, "likelihood": likelihood}
                          for n, (x, y) in zip(names, points)}}


LEG = ["leftHip", "leftKnee", "leftAnkle"]


class Compare(unittest.TestCase):
    def setUp(self):
        # Mocap rows 0..2: 2D angles 90, 120, 150; 3D angles 80, 110, 140
        # (the distal point moved out of the image plane).
        self.uv = np.array([triple(a) for a in (90, 120, 150)])
        xyz = []
        for a2, a3 in ((90, 80), (120, 110), (150, 140)):
            t = math.radians(a3)
            xyz.append([(0, -100, 0), (0, 0, 0), (-100 * math.sin(t), -100 * math.cos(t), 0)])
        self.xyz = np.array(xyz, dtype=float)
        # MediaPipe frames 0..2: 100, 130, 160.
        self.frames = [mp_frame(triple(a), LEG) for a in (100, 130, 160)]

    def test_signs_first_minus_second(self):
        d, drop = o.compare(self.frames, self.uv, self.xyz, [0, 1, 2], LEG, [0, 1, 2], 0, "s")
        for got, want in ((d["A"].values, [10, 10, 10]), (d["B"].values, [20, 20, 20]),
                          (d["C"].values, [10, 10, 10])):
            np.testing.assert_allclose(got, want, atol=1e-9)
        self.assertEqual(drop, [3, 0])

    def test_shift_moves_the_mocap_stream_only(self):
        # Offset +1: MediaPipe frame i (100, 130) against mocap row i + 1 (120, 150).
        d, _ = o.compare(self.frames, self.uv, self.xyz, [0, 1, 2], LEG, [0, 1, 2], 1, "s")
        np.testing.assert_allclose(d["A"].values, [-20, -20], atol=1e-9)
        np.testing.assert_allclose(d["C"].values, [10, 10], atol=1e-9)

    def test_unmeasurable_frame_counts_as_dropped(self):
        self.frames[1] = mp_frame(triple(130), LEG, likelihood=0.3)
        d, drop = o.compare(self.frames, self.uv, self.xyz, [0, 1, 2], LEG, [0, 1, 2], 0, "s")
        self.assertEqual(drop, [3, 1])
        self.assertEqual((len(d["A"].values), len(d["B"].values), len(d["C"].values)), (2, 2, 3))

    def test_only_listed_rows(self):
        d, _ = o.compare(self.frames, self.uv, self.xyz, [2], LEG, [0, 1, 2], 0, "s")
        self.assertEqual(len(d["A"].values), 1)


class SwapCheck(unittest.TestCase):
    def test_unswapped_keeps_only_uncrossed_frames(self):
        # Mocap columns: 0 hip, 1 near knee, 2 ankle, 3 far knee.
        near_knee, far_knee = (0.0, 0.0), (300.0, 0.0)
        uv = np.array([[(0, -100), near_knee, (100, 0), far_knee]] * 2, dtype=float)
        names = LEG + ["rightKnee"]
        ok = mp_frame([(0, -100), (5, 0), (100, 0), (295, 0)], names)        # 90 deg-ish, labels right
        crossed = mp_frame([(0, -100), (295, 0), (100, 0), (5, 0)], names)   # labels crossed
        checked, swapped, unswapped = o.swap_check(
            [ok, crossed], uv, [0, 1], "left", "right", [0, 1, 2], (1, 3), 0, "s")
        self.assertEqual((checked, swapped), (2, 1))
        self.assertEqual(len(unswapped.values), 1)
        want = o.joint_angle((0, -100), (5, 0), (100, 0)) - 90.0
        self.assertAlmostEqual(unswapped.values[0], want)


class Pooling(unittest.TestCase):
    def rec(self, exercise, groups):
        r = o.Recording(stem="x", recording="PM_0", exercise=exercise, subject="s", set="tuning")
        for g, n in groups.items():
            d = o.Diffs()
            for _ in range(n):
                d.add(1.0, "s")
            r.diffs[(g, "A", 0)] = d
        return r

    def test_headline_groups(self):
        self.assertEqual(o.headline_groups("knee"), ("near",))
        self.assertEqual(o.headline_groups("elbow"), ("left", "right"))

    def test_knee_headline_is_near_only_and_elbow_both_arms(self):
        recs = [self.rec("squat", {"near": 3, "far": 5}),
                self.rec("split_squat", {"near": 2, "far": 7}),
                self.rec("push_up", {"left": 4, "right": 6})]
        knee = o.pooled(recs, "knee", ("split_squat", "squat"), o.headline_groups("knee"), "A", 0)
        elbow = o.pooled(recs, "elbow", ("w_to_v_raise", "push_up"),
                         o.headline_groups("elbow"), "A", 0)
        self.assertEqual((len(knee.values), len(elbow.values)), (5, 10))

    def test_report_both_row_pools_both_arms(self):
        recs = [self.rec("push_up", {"left": 4, "right": 6})]
        line = next(l for l in o.report(recs, "all").splitlines()
                    if l.startswith("| elbow | Push-up (Ex3), front | both "))
        self.assertIn("| both | 10 |", line)


if __name__ == "__main__":
    unittest.main()
