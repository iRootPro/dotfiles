#!/usr/bin/env python3
"""Pi sync regressions. All sync/git operations use disposable fixtures, not HOME."""

import os
import shutil
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]


class PiSyncTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="pi sync tests ")
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.repo = self.base / "repo"
        self.snapshot = self.repo / "pi" / "agent"
        self.live = self.base / "live"
        self.home = self.base / "home"
        self.script = self.repo / "scripts" / "pi-sync.sh"
        self.script.parent.mkdir(parents=True)
        shutil.copy2(PROJECT / "scripts" / "pi-sync.sh", self.script)
        shutil.copy2(PROJECT / ".gitignore", self.repo / ".gitignore")
        for directory in (self.snapshot, self.live, self.home):
            directory.mkdir(parents=True)
        self.env = dict(os.environ, HOME=str(self.home), PI_CODING_AGENT_DIR=str(self.live))

    def put(self, root, name, content="fixture\n"):
        path = root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content)
        return path

    def run_sync(self, command, *flags):
        result = subprocess.run(
            ["bash", str(self.script), *flags, command],
            env=self.env, cwd=self.repo, capture_output=True, text=True,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result.stdout

    def directions(self):
        return (("backup", self.live, self.snapshot), ("restore", self.snapshot, self.live))

    def tree(self, root):
        if not root.exists():
            return None
        result = {}
        for path in [root, *sorted(root.rglob("*"))]:
            info = path.lstat()
            name = str(path.relative_to(root))
            if path.is_symlink():
                data = ("link", os.readlink(path))
            elif path.is_file():
                data = ("file", path.read_bytes())
            else:
                data = ("dir",)
            result[name] = (info.st_mode, info.st_mtime_ns, data)
        return result

    def test_backup_and_restore_copy_managed_assets(self):
        assets = (
            "extensions/custom.ts", "extensions/tool/config.json", "skills/custom/SKILL.md",
            "prompts/custom.md", "themes/custom.json", "AGENTS.md", "intercom/config.json",
        )
        for command, source, target in self.directions():
            with self.subTest(command=command):
                for name in assets:
                    self.put(source, name, command + "\n")
                self.run_sync(command)
                for name in assets:
                    self.assertEqual((target / name).read_text(), command + "\n")

    def test_matching_files_are_updated_without_deleting_destination_only_assets(self):
        for command, source, target in self.directions():
            with self.subTest(command=command):
                self.put(source, "extensions/shared.ts", "updated configuration\n")
                self.put(target, "extensions/shared.ts", "old configuration\n")
                keep = self.put(target, "extensions/local-only/nested.ts", "keep\n")
                self.run_sync(command)
                self.assertEqual((target / "extensions/shared.ts").read_text(), "updated configuration\n")
                self.assertTrue(keep.is_file())
                self.assertEqual(keep.read_text(), "keep\n")

    def test_secrets_and_runtime_are_excluded_in_both_directions(self):
        excluded = (
            "logs/review.jsonl", "nested/logs/review.json", "nested/history.jsonl",
            "debug.log", "process.pid", "process.sock", "cache/data.json",
            "caches/data.json", ".cache/data.json", "node_modules/pkg/index.js",
            "__pycache__/code.pyc", "code.pyc", ".env", ".env.local", "private.pem",
            "private.key", "access-token.json", "accessToken.json", "credentials.json",
            "Credentials.json", "client_secret.json", "client_secrets.json", "auth.json",
            "sessions/fake-session.json", "npm/pkg/index.js", "git/pkg/index.js",
            "run-history.jsonl", "pi-codex-image-gen-install.json",
        )
        for command, source, target in self.directions():
            with self.subTest(command=command):
                for name in excluded:
                    self.put(source, "extensions/" + name)
                self.put(source, "extensions/allowed/config.json", "safe\n")
                # A protected destination file must not be overwritten either.
                protected = self.put(target, "extensions/logs/local.jsonl", "keep runtime\n")
                self.put(source, "extensions/logs/local.jsonl", "do not copy\n")
                self.run_sync(command)
                self.assertEqual((target / "extensions/allowed/config.json").read_text(), "safe\n")
                self.assertEqual(protected.read_text(), "keep runtime\n")
                for name in excluded:
                    self.assertFalse((target / "extensions" / name).exists(), name)
                # Reset managed trees so the next direction does not inherit fixtures.
                shutil.rmtree(self.live / "extensions")
                shutil.rmtree(self.snapshot / "extensions")

    def test_root_auth_sessions_and_package_state_are_not_synced(self):
        for command, source, target in self.directions():
            with self.subTest(command=command):
                names = ("auth.json", "sessions/fake.json", "npm/pkg/index.js", "git/pkg/index.js")
                for name in names:
                    self.put(source, name)
                self.run_sync(command)
                for name in names:
                    self.assertFalse((target / name).exists(), name)
                for name in names:
                    path = source / name
                    path.unlink()
                for directory in ("sessions", "npm", "git"):
                    shutil.rmtree(source / directory)

    def test_dry_run_is_read_only_with_existing_destination(self):
        for command, source, target in self.directions():
            with self.subTest(command=command):
                self.put(source, "extensions/preview.ts", command + "\n")
                self.put(source, "extensions/logs/hidden-review.jsonl")
                self.put(target, "extensions/local-only.ts", "keep\n")
                before = (self.tree(self.snapshot), self.tree(self.live))
                output = self.run_sync(command, "--dry-run")
                self.assertEqual(before, (self.tree(self.snapshot), self.tree(self.live)))
                self.assertNotIn("hidden-review.jsonl", output)
                self.assertIn("Dry run", output)

    def test_dry_run_does_not_create_missing_destination(self):
        for command, source, target in self.directions():
            with self.subTest(command=command):
                source.mkdir(parents=True, exist_ok=True)
                self.put(source, "extensions/preview.ts")
                self.put(source, "intercom/config.json", "{}\n")
                shutil.rmtree(target)
                before = self.tree(source)
                self.run_sync(command, "--dry-run")
                self.assertFalse(target.exists())
                self.assertEqual(before, self.tree(source))
                target.mkdir(parents=True)

    def test_restore_preserves_existing_settings(self):
        self.put(self.snapshot, "settings.template.json", '{"packages": []}\n')
        settings = self.put(self.live, "settings.json", '{"theme": "custom"}\n')
        settings.chmod(0o640)
        before = settings.stat()
        self.run_sync("restore")
        self.assertEqual(settings.read_text(), '{"theme": "custom"}\n')
        self.assertEqual(stat.S_IMODE(settings.stat().st_mode), 0o640)
        self.assertEqual(settings.stat().st_mtime_ns, before.st_mtime_ns)

    def test_restore_preserves_dangling_settings_symlink(self):
        self.put(self.snapshot, "settings.template.json", '{"packages": []}\n')
        settings = self.live / "settings.json"
        settings.symlink_to(self.base / "missing-settings.json")
        self.run_sync("restore")
        self.assertTrue(settings.is_symlink())
        self.assertFalse((self.base / "missing-settings.json").exists())

    def test_restore_creates_private_settings_only_when_missing(self):
        template = self.put(self.snapshot, "settings.template.json", '{"packages": []}\n')
        self.run_sync("restore", "--dry-run")
        self.assertFalse((self.live / "settings.json").exists())
        self.run_sync("restore")
        settings = self.live / "settings.json"
        self.assertEqual(settings.read_bytes(), template.read_bytes())
        self.assertEqual(stat.S_IMODE(settings.stat().st_mode), 0o600)

    def test_runtime_ignore_rules_do_not_hide_portable_configs(self):
        subprocess.run(["git", "init", "-q", str(self.repo)], check=True, env=self.env)
        ignored = (
            "pi/agent/extensions/tool/logs/review.jsonl",
            "pi/agent/skills/tool/data/history.jsonl",
            "pi/agent/extensions/tool/cache/data.json",
            "pi/agent/extensions/tool/caches/data.json",
            "pi/agent/extensions/tool/.cache/data.json",
            "pi/agent/extensions/tool/node_modules/pkg/index.js",
            "pi/agent/extensions/pi-codex-image-gen-install.json",
        )
        for path in ignored:
            with self.subTest(path=path):
                result = subprocess.run(
                    ["git", "check-ignore", "--no-index", path], cwd=self.repo, env=self.env,
                    capture_output=True, text=True,
                )
                self.assertEqual(result.returncode, 0, path)
        for path in ("pi/agent/extensions/tool/config.json", "pi/agent/skills/tool/SKILL.md"):
            result = subprocess.run(
                ["git", "check-ignore", "--no-index", path], cwd=self.repo, env=self.env,
                capture_output=True, text=True,
            )
            self.assertEqual(result.returncode, 1, path)


if __name__ == "__main__":
    unittest.main(verbosity=2)
