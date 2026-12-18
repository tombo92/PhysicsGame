"""Release version rules (.github/scripts/release_version.py).

Run: python3 -m unittest discover -s tests/release
"""

from __future__ import annotations

import importlib.util
import unittest
from pathlib import Path

_ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location(
    "release_version", _ROOT / ".github" / "scripts" / "release_version.py"
)
rv = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(rv)


class Decide(unittest.TestCase):
    def test_first_release_uses_version_as_is(self):
        self.assertEqual(rv.decide("1.0.0", None, []), ("1.0.0", False))

    def test_game_change_is_a_patch_release(self):
        self.assertEqual(rv.decide("1.0.0", "v1.0.0", ["godot/scenes/x.gd"]), ("1.0.1", True))

    def test_patch_counts_from_the_tag_not_a_stale_file(self):
        self.assertEqual(rv.decide("1.0.2", "v1.0.4", ["router.py"]), ("1.0.5", True))

    def test_hand_bumped_minor_is_released_as_is(self):
        self.assertEqual(rv.decide("1.1.0", "v1.0.7", ["VERSION"]), ("1.1.0", False))

    def test_hand_bumped_major_is_released_as_is(self):
        self.assertEqual(rv.decide("2.0.0", "v1.4.2", ["VERSION", "web/bob.pck"]), ("2.0.0", False))

    def test_docs_tests_and_ci_only_make_no_release(self):
        changed = ["docs/levels.md", "README.md", "tests/web/smoke.py",
                   ".github/workflows/godot.yml", ".gitattributes"]
        self.assertEqual(rv.decide("1.0.0", "v1.0.0", changed), (None, False))

    def test_nothing_changed_makes_no_release(self):
        self.assertEqual(rv.decide("1.0.0", "v1.0.0", []), (None, False))

    def test_web_templates_and_static_are_shipped(self):
        for path in ("web/bob.pck", "templates/bob.html", "static/bob.js", "engine/x.py", "VERSION"):
            self.assertTrue(rv.is_shipped(path), path)

    def test_rejects_a_malformed_version(self):
        with self.assertRaises(ValueError):
            rv.decide("1.0", None, [])


class LastTag(unittest.TestCase):
    def test_highest_semver_wins_not_lexical(self):
        tags = ["v1.0.9", "v1.0.10", "v1.0.2"]
        self.assertEqual(max(tags, key=rv.parse), "v1.0.10")


class SyncGodot(unittest.TestCase):
    def test_project_and_presets_follow_version(self):
        project = 'config/name="Bob"\nconfig/version="1.0.0"\n'
        presets = ('application/short_version="1.0.0"\napplication/version="1.0.0"\n'
                   'version/code=1\nversion/name="1.0.0"\n')
        p, e = rv.sync_godot_versions("1.0.1", project, presets)
        self.assertIn('config/version="1.0.1"', p)
        self.assertEqual(e.count('"1.0.1"'), 3)
        self.assertIn("version/code=1", e)

    def test_repo_files_match_version(self):
        version = (_ROOT / "VERSION").read_text(encoding="utf-8").strip()
        project = (_ROOT / "godot" / "project.godot").read_text(encoding="utf-8")
        presets = (_ROOT / "godot" / "export_presets.cfg").read_text(encoding="utf-8")
        self.assertEqual(rv.sync_godot_versions(version, project, presets), (project, presets),
                         "godot/project.godot or export_presets.cfg disagree with VERSION")


if __name__ == "__main__":
    unittest.main()
