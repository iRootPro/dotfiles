"""Use disposable homes; all package-manager calls are stubbed."""

import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class BootstrapTests(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory(prefix="dotfiles bootstrap ")
        self.addCleanup(scratch.cleanup)
        base = Path(scratch.name)
        self.home = base / "home"
        self.home.mkdir()
        self.fakebin = base / "bin"
        self.fakebin.mkdir()
        self.log = base / "brew.log"
        self.env = {
            "HOME": str(self.home),
            "PATH": f"{self.fakebin}:/usr/bin:/bin",
            "BREW_TEST_LOG": str(self.log),
        }
        self.stub("uname", "echo Darwin")
        self.stub(
            "brew",
            'printf "%s\\n" "$*" >>"$BREW_TEST_LOG"\n'
            'case "$1 $2" in\n'
            '  "bundle list") printf "fish\\nsesh\\nlocal/tap/workmux\\n";;\n'
            '  "bundle install"|"autoremove --dry-run") ;;\n'
            '  "leaves --installed-on-request") printf "fish\\nsesh\\nworkmux\\nextra\\n";;\n'
            '  "--cache ") ;;\n'
            '  *) exit 99;;\n'
            'esac',
        )

    def stub(self, name, body):
        path = self.fakebin / name
        path.write_text("#!/bin/sh\n" + body + "\n")
        path.chmod(0o755)

    def run_script(self, script, *args, status=0, root=ROOT):
        result = subprocess.run(
            ["/bin/bash", str(root / script), *args],
            env=self.env, cwd=root, capture_output=True, text=True,
        )
        self.assertEqual(result.returncode, status, result.stdout + result.stderr)
        return re.sub(r"\x1b\[[0-9;]*m", "", result.stdout + result.stderr)

    def test_preview_does_not_create_files_or_invoke_brew(self):
        output = self.run_script("install.sh", "--dry-run")
        self.assertIn(".config/opencode/opencode.jsonc", output)
        self.assertFalse(list(self.home.iterdir()))
        self.assertFalse(self.log.exists())

    def test_links_keep_opencode_local_files_and_saved_theme(self):
        config = self.home / ".config/opencode"
        config.mkdir(parents=True)
        local = config / "local-settings.json"
        local.write_text("local\n")
        theme = self.home / ".local/state/dotfiles/theme/current"
        theme.parent.mkdir(parents=True)
        theme.write_text("kanagawa\n")
        self.run_script("install.sh", "--links-only")
        self.run_script("install.sh", "--links-only")
        self.assertTrue((config / "opencode.jsonc").is_symlink())
        self.assertFalse(config.is_symlink())
        self.assertEqual(local.read_text(), "local\n")
        self.assertEqual(theme.read_text(), "kanagawa\n")
        self.assertFalse(self.log.exists())

    def test_conflicts_abort_before_other_changes_with_opt_in_backup(self):
        config = self.home / ".zshrc"
        config.symlink_to("missing-zshrc")
        output = self.run_script("install.sh", status=1)
        self.assertIn("Конфликт", output)
        self.assertEqual(os.readlink(config), "missing-zshrc")
        self.assertFalse((self.home / ".config").exists())
        self.assertFalse(self.log.exists())
        self.run_script("install.sh", "--links-only", "--backup", "--dry-run")
        self.assertFalse(list(self.home.glob(".zshrc.bak.*")))
        self.run_script("install.sh", "--links-only", "--backup")
        backup, = self.home.glob(".zshrc.bak.*")
        self.assertEqual(os.readlink(backup / "original"), "missing-zshrc")
        self.assertEqual(config.resolve(), ROOT / ".zshrc")

    def test_foreign_parent_is_never_followed(self):
        elsewhere = self.home.parent / "other-config"
        elsewhere.mkdir()
        (self.home / ".config").symlink_to(elsewhere, target_is_directory=True)
        self.run_script("install.sh", "--links-only", "--backup", status=1)
        self.assertFalse(list(elsewhere.iterdir()))
        self.assertFalse((self.home / ".zshrc").exists())

    def test_packages_only_does_not_link_configs_or_upgrade(self):
        self.run_script("install.sh", "--packages-only")
        self.assertFalse(list(self.home.iterdir()))
        self.assertEqual(
            self.log.read_text().splitlines(),
            [f"bundle install --no-upgrade --file={ROOT / 'Brewfile'}"],
        )

    def test_missing_git_template_is_rejected_before_packages_or_links(self):
        repo = self.home.parent / "repo"
        (repo / "config").mkdir(parents=True)
        shutil.copy2(ROOT / "install.sh", repo / "install.sh")
        (repo / ".zshrc").touch()
        (repo / "config/links.tsv").write_text("all\t.zshrc\t.zshrc\n")
        output = self.run_script("install.sh", root=repo, status=1)
        self.assertIn(".gitconfig.template", output)
        self.assertFalse(list(self.home.iterdir()))
        self.assertFalse(self.log.exists())

    def test_apt_skips_already_installed_packages(self):
        self.stub("uname", "echo Linux")
        self.stub("sudo", 'printf "%s\\n" "$*" >>"$BREW_TEST_LOG"')
        self.stub("apt", "exit 99")
        self.stub("dpkg-query", '[ "$3" = fish ] && printf installed')
        self.stub("fc-list", "echo Meslo")
        for cmd in ("starship", "zoxide", "eza", "delta", "lazygit", "sesh",
                    "workmux", "gitmux", "bat", "fd"):
            self.stub(cmd, "exit 99")
        self.run_script("install.sh", "--packages-only")
        calls = self.log.read_text().splitlines()
        self.assertIn("apt update -qq", calls)
        self.assertIn("apt install --no-upgrade -y -qq neovim", calls)
        self.assertFalse(any(call.endswith(" fish") for call in calls))

    def test_cleanup_lists_only_formulas_outside_brewfile(self):
        output = self.run_script("cleanup.sh")
        self.assertIn("    extra\n", output)
        for formula in ("fish", "sesh", "workmux"):
            self.assertNotIn(f"    {formula}\n", output)
        self.assertNotIn("brew uninstall", output)
        self.assertIn("bundle list --formula", self.log.read_text())


if __name__ == "__main__":
    unittest.main()
