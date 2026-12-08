"""Tests for near_side.py on synthetic input (no dataset files, no numpy).

Run locally (not in CI; no Python step joins CI or the hook):
  python3 -I tool/datasets/rehab24_6/test_near_side.py
"""
import math
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import near_side as n  # noqa: E402

NAN = math.nan


def frame(left_dx, right_dx):
    """26 joints at x = 100; toes offset by the given dx (None: not finite)."""
    row = [(100.0, 0.0)] * 26
    row = list(row)
    if left_dx is None:
        row[n.LEFT_TOE] = (NAN, NAN)
    else:
        row[n.LEFT_TOE] = (100.0 + left_dx, 0.0)
    if right_dx is None:
        row[n.RIGHT_TOE] = (NAN, NAN)
    else:
        row[n.RIGHT_TOE] = (100.0 + right_dx, 0.0)
    return row


class FrameFacing(unittest.TestCase):
    def test_toes_to_image_right_face_right(self):
        self.assertEqual(n.frame_facing(frame(20, 15)), 1)

    def test_toes_to_image_left_face_left(self):
        self.assertEqual(n.frame_facing(frame(-20, -15)), -1)

    def test_mean_over_both_feet(self):
        # One foot turned slightly the other way; the mean decides.
        self.assertEqual(n.frame_facing(frame(25, -5)), 1)

    def test_one_foot_missing_uses_the_other(self):
        self.assertEqual(n.frame_facing(frame(None, -10)), -1)

    def test_no_finite_foot_is_unknown(self):
        self.assertIsNone(n.frame_facing(frame(None, None)))

    def test_flat_is_unknown(self):
        self.assertIsNone(n.frame_facing(frame(0, 0)))


class NearSide(unittest.TestCase):
    def test_facing_right_shows_the_right_side(self):
        self.assertEqual(n.near_side([1, 1, -1, None]), ("right", 2, 3))

    def test_facing_left_shows_the_left_side(self):
        self.assertEqual(n.near_side([-1, -1, 1]), ("left", 2, 3))

    def test_tie_or_nothing_gives_no_side(self):
        self.assertEqual(n.near_side([1, -1]), (None, 0, 2))
        self.assertEqual(n.near_side([None]), (None, 0, 0))


class Wanted(unittest.TestCase):
    def fixture(self, view, set_):
        return {"header": {"cameraView": view, "dataset": {"set": set_}}}

    def test_tuning_side_view_only(self):
        self.assertTrue(n.wanted(self.fixture("side", "tuning")))
        self.assertFalse(n.wanted(self.fixture("side", "held-out")))
        self.assertFalse(n.wanted(self.fixture("front", "tuning")))


class RepFrames(unittest.TestCase):
    def test_only_frames_inside_labelled_reps(self):
        fixture = {
            "labels": {"reps": [
                {"startUs": 100, "endUs": 200},
                {"startUs": 400, "endUs": 400},
            ]},
            "frames": [{"timestampUs": t} for t in (0, 100, 150, 200, 300, 400, 500)],
        }
        self.assertEqual(n.rep_frame_indices(fixture), [1, 2, 3, 5])


if __name__ == "__main__":
    unittest.main()
