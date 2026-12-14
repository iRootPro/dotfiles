#!/usr/bin/env python3
"""Check app-local ignore policy using fake files in a disposable Git repository."""

import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]


class IgnorePolicyTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="dotfiles ignore tests ")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.env = dict(os.environ, HOME=str(self.root))
        shutil.copy2(PROJECT / ".gitignore", self.root / ".gitignore")
        subprocess.run(["git", "init", "-q", str(self.root)], check=True, env=self.env)

    def check_ignore(self, path):
        return subprocess.run(
            ["git", "check-ignore", "--no-index", path],
            cwd=self.root, env=self.env, capture_output=True, text=True,
        )

    def test_runtime_and_disabled_plugin_backups_are_ignored(self):
        for path in (
            ".config/rnodeconf/firmware/device_db/00000001",
            ".config/rnodeconf/firmware/serial.counter",
            ".config/rnodeconf/update/1.86/firmware.bin",
            ".config/rnodeconf/update/release_info.json",
            ".config/zed/prompts/prompts-library-db.0.mdb/data.mdb",
            ".config/zed/prompts/prompts-library-db.1.mdb/lock.mdb",
            ".config/opencode/disabled-plugins/20260921-175219/opencode.jsonc",
            ".config/opencode/disabled-plugins/20260921-175219/plugins/status.js",
        ):
            with self.subTest(path=path):
                self.assertEqual(self.check_ignore(path).returncode, 0, path)

    def test_portable_configs_and_active_plugins_remain_visible(self):
        for path in (
            ".config/rnodeconf/config.json",
            ".config/zed/settings.json",
            ".config/zed/prompts/portable.md",
            ".config/opencode/opencode.jsonc",
            ".config/opencode/plugins/status.ts",
            ".config/opencode/commands/work.md",
            ".config/opencode/skills/custom/SKILL.md",
            ".config/herdr/config.toml",
            ".config/agterm/hooks.conf",
        ):
            with self.subTest(path=path):
                self.assertEqual(self.check_ignore(path).returncode, 1, path)

    def test_ignored_files_stay_on_disk_but_out_of_untracked_listing(self):
        runtime = ".config/zed/prompts/prompts-library-db.0.mdb/data.mdb"
        config = ".config/zed/settings.json"
        for name in (runtime, config):
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("fake fixture, not real app state\n")
        result = subprocess.run(
            ["git", "ls-files", "--others", "--exclude-standard"],
            cwd=self.root, env=self.env, capture_output=True, text=True, check=True,
        )
        self.assertNotIn(runtime, result.stdout.splitlines())
        self.assertIn(config, result.stdout.splitlines())
        self.assertEqual((self.root / runtime).read_text(), "fake fixture, not real app state\n")


if __name__ == "__main__":
    unittest.main(verbosity=2)
