"""Doctor scope/output regressions using disposable Git/HOME and local command stubs."""

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BASH = shutil.which("bash") or ""
GIT = shutil.which("git") or ""
FISH = shutil.which("fish")
FIND = shutil.which("find") or ""


@unittest.skipUnless(BASH and GIT and FIND, "bash/git/find required for fixtures")
class DoctorTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="doctor scope tests ")
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.repo = self.base / "repo"
        self.home = self.base / "home"
        self.fakebin = self.base / "bin"
        for path in (self.repo, self.home / ".config", self.fakebin, self.base / "tmp"):
            path.mkdir(parents=True)
        self.log = self.base / "calls.jsonl"
        self.env = {
            "PATH": str(self.fakebin) + os.pathsep + "/usr/bin:/bin",
            "HOME": str(self.home), "USER": "doctor-fixture", "LANG": "C.UTF-8",
            "TMPDIR": str(self.base / "tmp"),
            "XDG_CONFIG_HOME": str(self.base / "xdg-config"),
            "XDG_CACHE_HOME": str(self.base / "xdg-cache"),
            "XDG_DATA_HOME": str(self.base / "xdg-data"),
            "GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_OPTIONAL_LOCKS": "0", "DOCTOR_TEST_LOG": str(self.log),
        }
        shutil.copy2(ROOT / "doctor.sh", self.repo / "doctor.sh")
        (self.repo / "config").mkdir()
        shutil.copy2(ROOT / "config/links.tsv", self.repo / "config/links.tsv")
        stub = self.fakebin / "fixture-command"
        stub.write_text(
            f"#!{sys.executable}\n"
            "import json, os, sys\n"
            "from pathlib import Path\n"
            f"REAL_BASH = {BASH!r}\nREAL_GIT = {GIT!r}\n"
            f"REAL_FISH = {FISH!r}\nREAL_FIND = {FIND!r}\n"
            "name = Path(sys.argv[0]).name\nargs = sys.argv[1:]\n"
            "if name in {'bash', 'fish', 'find', 'brew'}:\n"
            "    with open(os.environ['DOCTOR_TEST_LOG'], 'a') as log:\n"
            "        flags = {k: os.environ.get(k) for k in ['HOMEBREW_NO_AUTO_UPDATE', 'HOMEBREW_NO_ANALYTICS', 'HOMEBREW_NO_COLOR', 'HOMEBREW_BUNDLE_NO_UPGRADE', 'HOMEBREW_BUNDLE_BREW_SKIP', 'HOMEBREW_BUNDLE_CASK_SKIP', 'HOMEBREW_BUNDLE_CHECK_ALREADY_OUTPUT_FORMULAE_ERRORS']}\n"
            "        log.write(json.dumps({'name': name, 'args': args, 'flags': flags}) + '\\n')\n"
            "if name == 'git':\n"
            "    if '--others' in args and os.environ.get('DOCTOR_TEST_GIT_FAIL'):\n"
            "        sys.stdout.write('scripts/partial.sh\\0'); sys.stdout.flush()\n"
            "        sys.exit(7)\n"
            "    os.execv(REAL_GIT, [REAL_GIT, *args])\n"
            "elif name == 'bash':\n"
            "    os.execv(REAL_BASH, [REAL_BASH, *args])\n"
            "elif name == 'find':\n"
            "    os.execv(REAL_FIND, [REAL_FIND, *args])\n"
            "elif name == 'fish':\n"
            "    if REAL_FISH:\n"
            "        os.execv(REAL_FISH, [REAL_FISH, '--no-config', *args])\n"
            "    files = [arg for arg in args if not arg.startswith('-')]\n"
            "    sys.exit(1 if files and 'BAD_SYNTAX' in Path(files[0]).read_text() else 0)\n"
            "elif name == 'uname':\n"
            "    print(os.environ.get('DOCTOR_TEST_OS', 'Linux'))\n"
            "elif name == 'dscl':\n"
            "    print('UserShell: /bin/fish')\n"
            "elif name == 'launchctl':\n"
            "    print('homebrew.mxcl.sketchybar\\ncom.koekeishiya.skhd\\ncom.koekeishiya.yabai')\n"
            "elif name == 'brew':\n"
            "    if args[:2] != ['bundle', 'check'] or any(not (a in ['--verbose', '--no-upgrade'] or a.startswith('--file=')) for a in args[2:]):\n"
            "        print('Error: unexpected/mutating brew command', file=sys.stderr); sys.exit(99)\n"
            "    state = os.environ.get('DOCTOR_TEST_BREW', 'current')\n"
            "    presence = '--no-upgrade' in args\n"
            "    if state == 'error' or (state == 'second-error' and presence):\n"
            "        print('Error: invalid Brewfile or failed query', file=sys.stderr); sys.exit(1)\n"
            "    if state == 'empty-success': sys.exit(0)\n"
            "    if state == 'noisy-success' or (state == 'second-noisy-success' and presence):\n"
            "        print(\"Error: incomplete query\\nThe Brewfile's dependencies are satisfied.\"); sys.exit(0)\n"
            "    if state == 'current' or (state in ['outdated', 'second-error'] and presence):\n"
            "        print(\"The Brewfile's dependencies are satisfied.\"); sys.exit(0)\n"
            "    packages = ['Formula fish', 'Cask font-demo'] if state == 'outdated' else ['Formula absent', 'Cask missing-demo']\n"
            "    if state == 'mixed': packages = ['Formula absent'] if presence else ['Formula absent', 'Formula fish', 'Cask font-demo']\n"
            "    if state == 'inconsistent': packages = ['Formula other'] if presence else ['Formula absent']\n"
            "    if state != 'no-banner': print(\"brew bundle can't satisfy your Brewfile's dependencies.\", file=sys.stderr)\n"
            "    if state == 'unknown':\n"
            "        print('→ Formula redis needs to be started.', file=sys.stderr)\n"
            "    else:\n"
            "        suffix = ' needs to be installed.' if presence and state != 'ambiguous-presence' else ' needs to be installed or updated.'\n"
            "        for package in packages: print('→ ' + package + suffix, file=sys.stderr)\n"
            "    if state != 'no-footer': print('Satisfy missing dependencies with `brew bundle install`.', file=sys.stderr)\n"
            "    sys.exit(2 if state == 'exit-two' else 1)\n"
            "elif name == 'nvim':\n"
            "    print('NVIM v0.12.0')\n"
            "elif name == 'getent':\n"
            "    print('doctor-fixture:x:1000:1000:fixture:/fixture:/bin/fish')\n"
            "elif name == 'tmux':\n"
            "    if args == ['-V']:\n"
            "        print('tmux 3.2' if os.environ.get('DOCTOR_TEST_WARNING') else 'tmux 3.3')\n"
            "    elif args[-1:] == ['default-shell']:\n"
            "        print('/bin/fish')\n"
            "elif name == 'jq':\n"
            "    values = {}; i = 0\n"
            "    while i < len(args):\n"
            "        if args[i] in {'--arg', '--argjson'}:\n"
            "            values[args[i+1]] = json.loads(args[i+2]) if args[i] == '--argjson' else args[i+2]\n"
            "            i += 3\n"
            "        else:\n"
            "            i += 1\n"
            "    values['ok'] = values['failures'] == 0\n"
            "    print(json.dumps(values))\n"
        )
        stub.chmod(0o755)
        commands = (
            "git bash fish find uname dscl launchctl brew nvim tmux getent jq fzf sesh eza rg fd bat delta "
            "starship zoxide kitty qutebrowser cmux gitmux workmux lazygit btop opencode "
            "lua-language-server gopls clangd yaml-language-server stylua prettier "
            "goimports dlv clang-format"
        )
        for name in commands.split():
            (self.fakebin / name).symlink_to(stub)
        self.put("bin/dotfiles", "#!/bin/sh\nexit 0\n")
        (self.fakebin / "dotfiles").symlink_to(self.repo / "bin/dotfiles")
        (self.home / ".local/bin").mkdir(parents=True)
        (self.home / ".local/bin/dotfiles").symlink_to(self.repo / "bin/dotfiles")
        self.put(".config/fish/config.fish", "# fixture\n")
        self.put(".config/fish/functions/owned.fish", "function owned\nend\n")
        self.put(".config/tmux/scripts/tmux-new-session.sh")
        (self.home / ".config/fish").symlink_to(self.repo / ".config/fish")
        (self.home / ".config/tmux").symlink_to(self.repo / ".config/tmux")
        self.git("init", "-q")
        self.commit()

    def put(self, name, content="#!/usr/bin/env bash\nexit 0\n", executable=True):
        path = self.repo / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content)
        path.chmod(0o755 if executable else 0o644)
        return path

    def git(self, *args):
        return subprocess.run(
            [GIT, "-C", str(self.repo), *args], env=self.env,
            capture_output=True, text=True, check=True,
        )

    def commit(self):
        self.git("add", "--all")
        self.git("-c", "user.name=Doctor Fixture", "-c", "user.email=doctor@example.invalid",
                 "-c", "core.hooksPath=/dev/null", "-c", "commit.gpgsign=false",
                 "commit", "-qm", "fixture")

    def run_doctor(self, *args, shell=BASH, **env):
        self.log.write_text("")
        result = subprocess.run(
            [shell, str(self.repo / "doctor.sh"), *args], cwd=self.repo,
            env={**self.env, **env}, capture_output=True, text=True, timeout=30,
        )
        if result.returncode != 2:
            self.assertEqual(result.stderr, "", result.stderr)
        self.assertEqual(list((self.base / "tmp").iterdir()), [], "Inventory temp leaked")
        return result

    def calls(self):
        return [json.loads(line) for line in self.log.read_text().splitlines()]

    def parsed(self):
        return {
            arg for call in self.calls() if call["name"] in {"bash", "fish"}
            for arg in call["args"] if not arg.startswith("-")
        }

    def test_managed_tracked_and_untracked_shell_errors_are_detected(self):
        for tracked in (True, False):
            with self.subTest(tracked=tracked):
                path = self.put("scripts/broken.sh", "if then\n# BAD_SYNTAX\n")
                if tracked:
                    self.commit()
                result = self.run_doctor()
                self.assertEqual(result.returncode, 1)
                self.assertIn("FAIL syntax scripts/broken.sh", result.stdout)
                self.assertIn(str(path), self.parsed())
                path.unlink()
                if tracked:
                    self.commit()

    def test_ignored_runtime_and_unregistered_roots_are_not_parsed(self):
        self.put(".gitignore", "ignored/\nscripts/ignored/\n", executable=False)
        bad_paths = [
            "ignored/broken.sh", "scripts/ignored/broken.sh",
            "scripts/node_modules/pkg/broken.sh", "scripts/vendor/broken.sh",
            "scripts/.worktrees/task/broken.sh", "scripts/worktrees/task/broken.sh",
            "scripts/cache/broken.sh", "scripts/.cache/broken.sh",
            "scripts/caches/broken.sh", "scripts/.venv/broken.sh",
            "tests/fixtures/broken.sh", ".config/tmux/plugins/pkg/broken.sh",
            ".config/fish/vendor/broken.fish", ".config/fish/.cache/broken.fish",
            ".config/agterm/agent-status/broken.sh", "unrelated/broken.sh",
        ]
        for name in bad_paths:
            self.put(name, "if then\n# BAD_SYNTAX\n")
        result = self.run_doctor()
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertFalse({str(self.repo / name) for name in bad_paths} & self.parsed())
        self.assertFalse(any(call["name"] == "find" for call in self.calls()))

    def test_tracked_vendor_runtime_and_fixtures_are_also_excluded(self):
        names = ["scripts/vendor/tracked.sh", "scripts/node_modules/pkg/tracked.sh",
                 "scripts/.worktrees/task/tracked.sh", "scripts/cache/tracked.sh",
                 ".config/fish/vendor/tracked.fish", "tests/fixtures/tracked.sh"]
        for name in names:
            self.put(name, "if then\n# BAD_SYNTAX\n")
        self.commit()
        result = self.run_doctor()
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertFalse({str(self.repo / name) for name in names} & self.parsed())

    def test_first_party_sketchybar_plugins_are_checked(self):
        path = self.put(".config/sketchybar/plugins/owned.sh", "if then\n")
        result = self.run_doctor()
        self.assertEqual(result.returncode, 1)
        self.assertIn(str(path), self.parsed())

    def test_each_fish_function_and_conf_d_file_is_checked_separately(self):
        for name in ("functions/broken.fish", "conf.d/broken.fish", "completions/broken.fish"):
            with self.subTest(name=name):
                path = self.put(".config/fish/" + name, "if\n# BAD_SYNTAX\n")
                result = self.run_doctor()
                self.assertEqual(result.returncode, 1, result.stdout)
                self.assertIn(str(path), self.parsed())
                self.assertIn("fish syntax .config/fish/" + name, result.stdout)
                path.unlink()
        self.assertTrue(all("--no-config" in call["args"] for call in self.calls()
                            if call["name"] == "fish"))

    def test_spaces_and_newlines_in_names_are_nul_safe(self):
        names = ["scripts/space name.sh", "scripts/new\nline.sh",
                 ".config/fish/conf.d/space name.fish", ".config/fish/conf.d/new\nline.fish"]
        for name in names:
            self.put(name, "# valid fixture\n")
        result = self.run_doctor("--json")
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertTrue(json.loads(result.stdout)["ok"])
        self.assertTrue({str(self.repo / name) for name in names} <= self.parsed())

    def test_file_and_parent_symlinks_are_not_followed(self):
        outside = self.base / "outside"
        outside.mkdir()
        (outside / "bad.sh").write_text("if then\n")
        (outside / "tracked.sh").write_text("if then\n")
        (outside / "bad.fish").write_text("if\n# BAD_SYNTAX\n")
        self.put("scripts/swapped/tracked.sh")
        self.commit()
        shutil.rmtree(self.repo / "scripts/swapped")
        (self.repo / "scripts/swapped").symlink_to(outside, target_is_directory=True)
        (self.repo / "scripts/link.sh").symlink_to(outside / "bad.sh")
        (self.repo / ".config/fish/functions/link.fish").symlink_to(outside / "bad.fish")
        result = self.run_doctor()
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertNotIn(str(self.repo / "scripts/link.sh"), self.parsed())
        self.assertNotIn(str(self.repo / "scripts/swapped/tracked.sh"), self.parsed())
        self.assertNotIn(str(self.repo / ".config/fish/functions/link.fish"), self.parsed())

    def test_tracked_paths_replaced_by_nested_repository_are_excluded(self):
        for marker in ("directory", "gitfile"):
            with self.subTest(marker=marker):
                path = self.put(f"scripts/checkout-{marker}/broken.sh")
                self.commit()
                args = ["init", "-q"]
                if marker == "gitfile":
                    args.append("--separate-git-dir=" + str(self.base / "nested-git"))
                self.git(*args, str(path.parent))
                path.write_text("if then\n")
                result = self.run_doctor()
                self.assertEqual(result.returncode, 0, result.stdout)
                self.assertNotIn(str(path), self.parsed())

    def test_explicit_managed_root_can_have_its_own_git_ancestor(self):
        path = self.put(".config/tmux/scripts/owned.sh", "if then\n")
        self.commit()
        self.git("init", "-q", str(self.repo / ".config/tmux"))
        result = self.run_doctor()
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertIn(str(path), self.parsed())
        self.assertIn(str(self.repo / ".config/tmux/scripts/tmux-new-session.sh"), self.parsed())

    def test_deleted_tracked_files_do_not_become_syntax_failures(self):
        path = self.put("scripts/deleted.sh")
        self.commit()
        path.unlink()
        result = self.run_doctor()
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertNotIn(str(path), self.parsed())

    def test_git_inventory_errors_fail_closed_without_find_fallback(self):
        result = self.run_doctor("--json", DOCTOR_TEST_GIT_FAIL="1")
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertFalse(json.loads(result.stdout)["ok"])
        self.assertFalse(any(call["name"] == "find" for call in self.calls()))
        self.assertFalse(any(path.endswith((".sh", ".fish")) for path in self.parsed()))

    def test_temporary_inventory_failure_is_not_a_successful_empty_scan(self):
        result = self.run_doctor("--json", TMPDIR=str(self.base / "missing-temp"))
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertFalse(json.loads(result.stdout)["ok"])
        self.assertFalse(any(call["name"] == "find" for call in self.calls()))
        self.assertFalse(any(path.endswith((".sh", ".fish")) for path in self.parsed()))

    def test_non_repository_does_not_fall_back_to_filesystem_scan(self):
        shutil.rmtree(self.repo / ".git")
        result = self.run_doctor()
        self.assertEqual(result.returncode, 1)
        self.assertIn("managed script inventory", result.stdout)
        self.assertFalse(any(call["name"] == "find" for call in self.calls()))

    def test_missing_primary_fish_config_is_reported(self):
        (self.repo / ".config/fish/config.fish").unlink()
        result = self.run_doctor()
        self.assertEqual(result.returncode, 1)
        self.assertIn("config.fish", result.stdout)

    def test_output_modes_agree_for_success_warning_and_failure(self):
        for state in ("success", "warning", "failure"):
            with self.subTest(state=state):
                env = {"DOCTOR_TEST_WARNING": "1"} if state == "warning" else {}
                if state == "failure":
                    self.put("scripts/broken.sh", "if then\n")
                full = self.run_doctor(**env)
                summary = self.run_doctor("--summary", **env)
                machine = self.run_doctor("--json", **env)
                data = json.loads(machine.stdout)
                expected_exit = 1 if state == "failure" else 0
                for result in (full, summary, machine):
                    self.assertEqual(result.returncode, expected_exit, result.stdout)
                self.assertEqual(set(data), {"ok", "root", "os", "checks", "failures", "warnings"})
                self.assertEqual(data["ok"], state != "failure")
                self.assertEqual(data["failures"], 1 if state == "failure" else 0)
                self.assertEqual(data["warnings"], 1 if state == "warning" else 0)
                self.assertEqual(data["root"], str(self.repo))
                self.assertEqual(data["os"], "Linux")
                clean = re.sub(r"\x1b\[[0-9;]*m", "", full.stdout)
                if state == "success":
                    self.assertIn(f"Result: all {data['checks']} checks passed", clean)
                    self.assertEqual(summary.stdout, f"OK {data['checks']} checks\n")
                else:
                    level = "FAIL" if state == "failure" else "WARN"
                    self.assertIn(f"{data['warnings']} warnings, {data['checks']} checks", clean)
                    prefix = f"{data['failures']} failures, " if state == "failure" else ""
                    self.assertEqual(summary.stdout, f"{level} {prefix}{data['warnings']} warnings, {data['checks']} checks\n")

    def test_checks_do_not_execute_sources_or_change_repo_or_index(self):
        marker = self.base / "must-not-exist"
        self.put("scripts/no-execute.sh", f'touch "{marker}"\n')
        self.put(".config/fish/conf.d/no-execute.fish", f'touch "{marker}"\n')
        self.commit()
        before = {str(path): (path.read_bytes(), path.stat().st_mode, path.stat().st_mtime_ns)
                  for path in self.repo.rglob("*") if path.is_file()}
        result = self.run_doctor("--json")
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertFalse(marker.exists())
        after = {str(path): (path.read_bytes(), path.stat().st_mode, path.stat().st_mtime_ns)
                 for path in self.repo.rglob("*") if path.is_file()}
        self.assertEqual(before, after)

    def setup_brew_fixture(self):
        self.put("Brewfile", 'brew "fish"\ncask "font-demo"\n', executable=False)
        theme = self.home / ".local/state/dotfiles/theme/sketchybar.env"
        theme.parent.mkdir(parents=True, exist_ok=True)
        theme.write_text("export SKETCHYBAR_HEIGHT=34\n")
        self.env["DOCTOR_TEST_OS"] = "Darwin"

    def assert_read_only_brew_calls(self):
        calls = [call for call in self.calls() if call["name"] == "brew"]
        self.assertTrue(calls)
        for call in calls:
            self.assertEqual(call["args"][:2], ["bundle", "check"])
            self.assertIn("--verbose", call["args"])
            self.assertIn("--file=" + str(self.repo / "Brewfile"), call["args"])
            self.assertTrue(all(arg in {"--verbose", "--no-upgrade"} or arg.startswith("--file=")
                                for arg in call["args"][2:]))
            for key in ("HOMEBREW_NO_AUTO_UPDATE", "HOMEBREW_NO_ANALYTICS", "HOMEBREW_NO_COLOR"):
                self.assertEqual(call["flags"][key], "1")

    def test_brew_current_missing_outdated_and_mixed_in_all_output_modes(self):
        self.setup_brew_fixture()
        for state, extra_warnings in (("current", 0), ("missing", 1), ("outdated", 1), ("mixed", 2)):
            with self.subTest(state=state):
                env = {"DOCTOR_TEST_BREW": state}
                full = self.run_doctor(**env)
                self.assertEqual(full.returncode, 0, full.stdout)
                if state == "current":
                    self.assertIn("Brewfile satisfied", full.stdout)
                if state in {"missing", "mixed"}:
                    self.assertIn("Brewfile missing packages: Formula absent", full.stdout)
                    self.assertIn("install missing entries", full.stdout)
                else:
                    self.assertNotIn("Brewfile missing packages:", full.stdout)
                if state in {"outdated", "mixed"}:
                    self.assertIn("Brewfile outdated packages:", full.stdout)
                    self.assertIn("Formula fish, Cask font-demo", full.stdout)
                    self.assertIn("targeted upgrades", full.stdout)
                else:
                    self.assertNotIn("Brewfile outdated packages:", full.stdout)
                summary = self.run_doctor("--summary", **env)
                machine = self.run_doctor("--json", **env)
                data = json.loads(machine.stdout)
                self.assertEqual(summary.returncode, 0)
                self.assertEqual(machine.returncode, 0)
                self.assertTrue(data["ok"])
                self.assertEqual(data["failures"], 0)
                # Three unrelated optional macOS tools are deliberately absent.
                self.assertEqual(data["warnings"], 3 + extra_warnings)
                clean = re.sub(r"\x1b\[[0-9;]*m", "", full.stdout)
                self.assertIn(f"Result: {data['warnings']} warnings, {data['checks']} checks", clean)
                self.assertEqual(summary.stdout, f"WARN {data['warnings']} warnings, {data['checks']} checks\n")
                self.assert_read_only_brew_calls()

    def test_outdated_only_report_with_system_bash(self):
        self.setup_brew_fixture()
        result = self.run_doctor(shell="/bin/bash", DOCTOR_TEST_BREW="outdated")
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("Brewfile outdated packages: Formula fish, Cask font-demo", result.stdout)
        self.assertNotIn("Brewfile missing packages:", result.stdout)

    def test_brew_query_and_protocol_errors_are_not_reported_as_missing(self):
        self.setup_brew_fixture()
        for state in ("error", "second-error", "unknown", "exit-two", "empty-success",
                      "noisy-success", "second-noisy-success", "inconsistent", "no-banner",
                      "no-footer", "ambiguous-presence"):
            with self.subTest(state=state):
                env = {"DOCTOR_TEST_BREW": state}
                full = self.run_doctor(**env)
                self.assertEqual(full.returncode, 1, full.stdout)
                self.assertIn("Homebrew Brewfile check failed", full.stdout)
                self.assertNotIn("Brewfile missing packages:", full.stdout)
                self.assertNotIn("Brewfile outdated packages:", full.stdout)
                summary = self.run_doctor("--summary", **env)
                machine = self.run_doctor("--json", **env)
                data = json.loads(machine.stdout)
                self.assertEqual(summary.returncode, 1)
                self.assertEqual(machine.returncode, 1)
                self.assertFalse(data["ok"])
                self.assertEqual(data["failures"], 1)
                self.assertEqual(data["warnings"], 3)
                self.assertTrue(summary.stdout.startswith("FAIL 1 failures,"))
                self.assert_read_only_brew_calls()

    def test_brew_check_does_not_inherit_skip_or_no_upgrade_filters(self):
        self.setup_brew_fixture()
        result = self.run_doctor(
            DOCTOR_TEST_BREW="outdated", HOMEBREW_BUNDLE_NO_UPGRADE="1",
            HOMEBREW_BUNDLE_BREW_SKIP="fish", HOMEBREW_BUNDLE_CASK_SKIP="font-demo",
            HOMEBREW_BUNDLE_CHECK_ALREADY_OUTPUT_FORMULAE_ERRORS="fish",
        )
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("Brewfile outdated packages:", result.stdout)
        self.assert_read_only_brew_calls()
        for call in self.calls():
            if call["name"] == "brew":
                for key in ("HOMEBREW_BUNDLE_NO_UPGRADE", "HOMEBREW_BUNDLE_BREW_SKIP",
                            "HOMEBREW_BUNDLE_CASK_SKIP", "HOMEBREW_BUNDLE_CHECK_ALREADY_OUTPUT_FORMULAE_ERRORS"):
                    self.assertIsNone(call["flags"][key])

    def test_brew_not_found_is_a_failure(self):
        self.setup_brew_fixture()
        (self.fakebin / "brew").unlink()
        systembin = self.base / "systembin"
        systembin.mkdir()
        for name in ("dirname", "awk", "grep", "cut", "realpath", "readlink", "mktemp", "rm"):
            path = shutil.which(name)
            assert path is not None, name
            (systembin / name).symlink_to(path)
        self.env["PATH"] = str(self.fakebin) + os.pathsep + str(systembin)
        result = self.run_doctor("--json")
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertFalse(json.loads(result.stdout)["ok"])
        self.assertFalse(any(call["name"] == "brew" for call in self.calls()))

    def test_brew_is_not_called_without_brewfile_or_on_linux(self):
        self.setup_brew_fixture()
        (self.repo / "Brewfile").unlink()
        result = self.run_doctor("--json")
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertFalse(any(call["name"] == "brew" for call in self.calls()))
        self.put("Brewfile", 'brew "fish"\n', executable=False)
        result = self.run_doctor("--json", DOCTOR_TEST_OS="Linux")
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertFalse(any(call["name"] == "brew" for call in self.calls()))

    def test_unknown_option_returns_usage_error(self):
        result = self.run_doctor("--not-an-option")
        self.assertEqual(result.returncode, 2)
        self.assertIn("Unknown option", result.stderr)


if __name__ == "__main__":
    unittest.main()
