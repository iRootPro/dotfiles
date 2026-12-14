"""Offline checks for pinned Pi packages and their installation runbook."""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PIN = re.compile(r"npm:(@[^/@\s]+/[^@\s]+|[^@\s]+)@(\d+\.\d+\.\d+)")


class PiBaselineTests(unittest.TestCase):
    def setUp(self):
        self.settings = json.loads(
            (ROOT / "pi/agent/settings.template.json").read_text()
        )
        self.runbook = (ROOT / "pi.md").read_text()

    def test_packages_have_unique_exact_pins_and_required_integrations(self):
        names = []
        for source in self.settings["packages"]:
            match = PIN.fullmatch(source)
            assert match is not None, source
            names.append(match.group(1))
        self.assertEqual(len(names), len(set(names)))
        self.assertTrue(
            {"pi-subagents", "pi-youtube-tools", "pi-lens", "@upstash/context7-pi",
             "@juicesharp/rpiv-todo", "pi-hud"}.issubset(names)
        )

    def test_runbook_table_matches_template(self):
        rows = re.findall(
            r"^\| `([^`]+)` \| `(\d+\.\d+\.\d+)` \|",
            self.runbook,
            re.MULTILINE,
        )
        self.assertEqual(len(rows), len(dict(rows)), "Duplicate package table rows")
        documented = {f"npm:{name}@{version}" for name, version in rows}
        self.assertEqual(documented, set(self.settings["packages"]))

    def test_install_commands_match_template_and_disable_lifecycle_scripts(self):
        blocks = [
            block for block in re.findall(r"```bash\n(.*?)```", self.runbook, re.DOTALL)
            if re.search(r"^\s*pi install npm:", block, re.MULTILINE)
        ]
        self.assertEqual(len(blocks), 1)
        block = blocks[0]
        sources = re.findall(r"^\s*pi install (npm:\S+)\s*$", block, re.MULTILINE)
        self.assertEqual(sources, self.settings["packages"])
        self.assertIn("export npm_config_ignore_scripts=true", block)
        self.assertIn("export npm_config_save_exact=true", block)
        self.assertIn("set -e", block)


if __name__ == "__main__":
    unittest.main()
