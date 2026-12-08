"""Tests for convert.py on synthetic input (no dataset files, no MediaPipe).

Run locally (not in CI; no Python step joins CI or the hook):
  python3 -I tool/datasets/rehab24_6/test_convert.py
  ... test_convert.py --update   # rewrite the golden fixture

The golden fixture test/fixtures/hand_made/rehab24_6_synthetic_squat_side.json
in packages/coach_core is written by this file from synthetic landmarks and read by coach_core's
fixture reader in test/fixtures/dataset_fixture_test.dart, so the converter's
output format and the reader are checked against each other.
"""
import re
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import convert as c  # noqa: E402

CORE = HERE.parents[2] / "packages" / "coach_core"
GOLDEN = CORE / "test" / "fixtures" / "hand_made" / "rehab24_6_synthetic_squat_side.json"
JOINT_DART = CORE / "lib" / "pose" / "joint.dart"


def row(video, rep, ex, person, first, last, orient, correct=1,
        extra17=0, extra18=0, mocap_err=0, subtype=""):
    return {
        "video_id": video, "repetition_number": str(rep), "exercise_id": ex,
        "person_id": str(person), "first_frame": str(first),
        "last_frame": str(last), "cam17_orientation": orient,
        "mocap_erroneous": str(mocap_err), "exercise_subtype": subtype,
        "lights_on": "1", "extra_person_in_cam17": str(extra17),
        "extra_person_in_cam18": str(extra18), "correctness": str(correct),
    }


def golden_plan():
    rows = [
        row("PM_999", 1, "6", 4, 1, 2, "front"),
        row("PM_999", 2, "6", 4, 3, 4, "front", correct=0),
        row("PM_999", 3, "6", 4, 5, 6, "half-profile"),
    ]
    plans, _ = c.plan(rows)
    return plans[0]


def golden_text():
    p = golden_plan()
    w, h = 1080, 1920
    times = c.frame_times_us([0.0, 33.333, 66.667, 66.667, 133.333, 166.667])
    points = []
    for i in range(6):
        if i == 4:
            points.append(None)  # a frame with no pose
            continue
        points.append([(0.25 + 0.01 * j, 0.5 + 0.005 * i, -0.1, 0.5 + j / 66)
                       for j in range(len(c.JOINTS))])
    frames = [c.landmark_frame(t, w, h, pt) for t, pt in zip(times, points)]
    reps, notes = c.labelled_reps(p, times)
    hdr = c.header(p, width=w, height=h, source="synthetic test landmarks",
                   mapping=c.LIKELIHOOD_MEDIAPIPE, joint_mapping={},
                   excluded=p.excluded, route="Synthetic golden fixture",
                   rep_count=len(reps), extra_notes=notes)
    return c.encode(hdr, c.script_for(p), reps, frames)


class CameraTest(unittest.TestCase):
    def test_front_view(self):
        self.assertEqual(c.camera_for("front", "front"), "Camera17")
        self.assertEqual(c.camera_for("profile", "front"), "Camera18")

    def test_side_view(self):
        self.assertEqual(c.camera_for("front", "side"), "Camera18")
        self.assertEqual(c.camera_for("profile", "side"), "Camera17")

    def test_half_profile_has_no_view(self):
        self.assertIsNone(c.camera_for("half-profile", "front"))
        self.assertIsNone(c.camera_for("half-profile", "side"))

    def test_unknown_orientation_fails(self):
        with self.assertRaises(ValueError):
            c.camera_for("back", "front")


class PlanTest(unittest.TestCase):
    def test_push_ups_filmed_in_profile_use_camera_18(self):
        plans, dropped = c.plan([row("PM_1", 1, "3", 4, 0, 9, "profile")])
        self.assertEqual([(p.camera, p.exercise, p.view) for p in plans],
                         [("Camera18", "push_up", "front")])
        self.assertEqual(dropped, [])

    def test_half_profile_reps_are_excluded_with_reason(self):
        plans, _ = c.plan([
            row("PM_1", 1, "6", 1, 0, 9, "front"),
            row("PM_1", 2, "6", 1, 10, 19, "half-profile"),
        ])
        (p,) = plans
        self.assertEqual(p.camera, "Camera18")
        self.assertEqual([r.repetition for r in p.reps], [1])
        self.assertEqual(p.excluded, [(2, c.HALF_PROFILE.format(view="side"))])

    def test_extra_person_two_or_more_in_the_camera_used_is_excluded(self):
        plans, _ = c.plan([
            row("PM_1", 1, "2", 1, 0, 9, "front", extra17=1),
            row("PM_1", 2, "2", 1, 10, 19, "front", extra17=2),
            row("PM_1", 3, "2", 1, 20, 29, "front", extra17=3),
            row("PM_1", 4, "2", 1, 30, 39, "front", extra18=3),  # other camera
        ])
        (p,) = plans
        self.assertEqual(p.camera, "Camera17")
        self.assertEqual([r.repetition for r in p.reps], [1, 4])
        self.assertEqual([n for n, _ in p.excluded], [2, 3])
        self.assertIn("extra person rated 2 in Camera17", p.excluded[0][1])

    def test_mocap_errors_are_excluded_from_mocap_only(self):
        plans, _ = c.plan([
            row("PM_1", 1, "3", 7, 0, 9, "profile", mocap_err=1),
            row("PM_1", 2, "3", 7, 10, 19, "profile"),
        ])
        (p,) = plans
        self.assertEqual([r.repetition for r in p.reps], [1, 2])
        self.assertEqual(p.mocap_excluded, [(1, c.MOCAP_ERROR)])

    def test_recording_without_the_view_is_left_out(self):
        plans, dropped = c.plan([row("PM_1", 1, "5", 2, 0, 9, "half-profile")])
        self.assertEqual(plans, [])
        self.assertEqual(dropped[0][0], "PM_1")

    def test_views_on_both_cameras_give_one_plan_per_camera(self):
        plans, _ = c.plan([
            row("PM_1", 1, "6", 6, 0, 9, "front"),
            row("PM_1", 2, "6", 6, 10, 19, "profile"),
        ])
        self.assertEqual([(p.camera, [r.repetition for r in p.reps]) for p in plans],
                         [("Camera17", [2]), ("Camera18", [1])])

    def test_ex1_is_not_converted(self):
        plans, dropped = c.plan([row("PM_1", 1, "1", 1, 0, 9, "front")])
        self.assertEqual((plans, dropped), ([], []))

    def test_set_comes_from_the_pre_registered_split(self):
        self.assertEqual(sorted(p for p, s in c.SPLIT.items() if s == "tuning"),
                         [1, 2, 3, 5, 6])
        self.assertEqual(sorted(p for p, s in c.SPLIT.items() if s == "held-out"),
                         [4, 7, 8, 9, 10])
        plans, _ = c.plan([row("PM_1", 1, "6", 9, 0, 9, "front")])
        self.assertEqual(plans[0].set, "held-out")

    def test_metadata_varying_within_a_recording_fails(self):
        with self.assertRaises(ValueError):
            c.plan([row("PM_1", 1, "6", 1, 0, 9, "front"),
                    row("PM_1", 2, "6", 2, 10, 19, "front")])


class FixtureTest(unittest.TestCase):
    def test_joint_order_matches_the_app(self):
        body = JOINT_DART.read_text()
        enum = body[body.index("enum Joint {"):]
        enum = enum[:enum.index("}")]
        names = re.findall(r"^\s+(\w+),", enum, flags=re.M)
        self.assertEqual(names, c.JOINTS)

    def test_frame_times_are_strictly_increasing(self):
        self.assertEqual(c.frame_times_us([0, 33.3334, 33.3334, 20, 100]),
                         [0, 33333, 33334, 33335, 100000])

    def test_landmarks_in_pixels_with_visibility_as_likelihood(self):
        pts = [(0.5, 0.25, -0.1, 0.9)] * 33
        f = c.landmark_frame(10, 1000, 2000, pts)
        self.assertEqual(f["landmarks"]["leftKnee"],
                         {"x": 500.0, "y": 500.0, "z": -100.0, "likelihood": 0.9})
        self.assertEqual(c.landmark_frame(10, 1, 1, None)["landmarks"], {})

    def test_script_groups_runs_of_labels(self):
        p = golden_plan()
        p.reps.append(c.Rep(9, 7, 8, False, "front", 0, 0, False))
        self.assertEqual([(s["reps"], s["fault"]) for s in c.script_for(p)["segments"]],
                         [(1, None), (2, "incorrect")])

    def test_rep_frames_are_1_based(self):
        reps, notes = c.labelled_reps(golden_plan(), [0, 10, 20, 30, 40])
        self.assertEqual([(r["startUs"], r["endUs"]) for r in reps], [(0, 10), (20, 30)])
        self.assertEqual(notes, [])

    def test_a_last_frame_one_past_the_video_is_clamped_with_a_note(self):
        reps, notes = c.labelled_reps(golden_plan(), [0, 10, 20])
        self.assertEqual(reps[1]["endUs"], 20)
        self.assertEqual(len(notes), 1)
        self.assertIn("Rep 2's last frame (4) is one past the 3 frames", notes[0])

    def test_rep_frames_further_outside_the_video_fail(self):
        with self.assertRaises(ValueError):
            c.labelled_reps(golden_plan(), [0, 1])
        p = golden_plan()
        p.reps[0].first_frame = 0  # 0 is not a 1-based frame
        with self.assertRaises(ValueError):
            c.labelled_reps(p, [0, 1, 2, 3])

    def test_mocap_frame_keeps_shared_finite_joints(self):
        names = [n for n in c.MOCAP_JOINTS.values()] + ["Head"]
        xy = [(float(i), 2.0 * i) for i in range(len(names))]
        xy[0] = (float("nan"), 1.0)
        f = c.mocap_frame(0, 10, 10, xy, names)
        self.assertNotIn("leftShoulder", f["landmarks"])
        self.assertEqual(f["landmarks"]["rightShoulder"],
                         {"x": 1.0, "y": 2.0, "z": 0.0, "likelihood": 1.0})
        self.assertEqual(len(f["landmarks"]), len(c.MOCAP_JOINTS) - 1)

    def test_golden_fixture_is_up_to_date(self):
        self.assertEqual(GOLDEN.read_text(encoding="utf-8"), golden_text(),
                         "run with --update to rewrite the golden fixture")


if __name__ == "__main__":
    if "--update" in sys.argv:
        GOLDEN.write_text(golden_text(), encoding="utf-8")
        print(f"wrote {GOLDEN}")
        sys.exit(0)
    unittest.main()
