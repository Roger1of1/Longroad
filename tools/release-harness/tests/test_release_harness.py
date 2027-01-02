#!/usr/bin/env python3
"""Tests for tools/check-release-harness.sh with a stand-in Longroad.app and stand-ins for the Mac's plutil and nm: a whole bundle passes as
each of the three shipping builds, Release is asked for everything the Beta is asked for (Roger, 28 December 2026: "测试版总是要放到正式版上的，
这是不用商量的"; D-UI-34), the testers' tools are Internal's alone, and a DEBUG harness is refused everywhere. Standard library only.

    python3 -I tools/release-harness/tests/test_release_harness.py
"""
from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HARNESS = ROOT / "tools" / "check-release-harness.sh"
SHIPPING = ["Release", "Internal", "Beta"]
FILM = ROOT / "Widget" / "DrawnFigure" / "drawn-film.json"
FONT = re.compile(r'"(LR(?:Film|Ground)[A-Za-z0-9]+-Regular)(?:\.ttf)?"')
NOTICE = "WidgetAnimation-MIT.txt"
PICTURE = re.compile(r'"file"\s*:\s*"([^"]+)"')

# `plutil -extract UIAppFonts xml1 -o - FILE` and `plutil -convert xml1 -o - FILE`, for the XML property lists of this repository.
PLUTIL = """#!/bin/sh
for file; do :; done
if [ "$1" = -extract ]; then
  grep -q "<key>$2</key>" "$file" || exit 1
  sed -n "/<key>$2<\\/key>/,/<\\/array>/p" "$file"
else
  cat "$file"
fi
"""
# `xcrun nm -u -j EXECUTABLE`: a stand-in executable imports nothing.
XCRUN = "#!/bin/sh\nexit 0\n"

# One font named by its file, as his are, and one by its font's name, as the ground's are.
SMALL_FONTS = ["LRFilmA-Regular.ttf", "LRGroundB-Regular.ttf"]


def small_film(ages: tuple[str, ...] = ("child", "middle", "old")) -> str:
    return json.dumps({"ages": {age: {"channels": {"walk": {"file": "LRFilmA-Regular.ttf"}}, "ground": {"fonts": {"clear": "LRGroundB-Regular"}}}
                                for age in ages}}, indent=1)


def info_plist(fonts: list[str]) -> str:
    rows = "".join(f"\t\t<string>{name}</string>\n" for name in ["Nunito.ttf"] + fonts)
    return f"<plist><dict>\n\t<key>UIAppFonts</key>\n\t<array>\n{rows}\t</array>\n</dict></plist>\n"


class Harness(unittest.TestCase):
    def setUp(self):
        self.folder = Path(tempfile.mkdtemp(prefix="release-harness-"))
        self.addCleanup(shutil.rmtree, self.folder)
        self.app = self.folder / "Longroad.app"
        self.widget = self.app / "PlugIns" / "LongroadWidget.appex"
        self.widget.mkdir(parents=True)
        tools = self.folder / "bin"
        tools.mkdir()
        for name, text in (("plutil", PLUTIL), ("xcrun", XCRUN)):
            (tools / name).write_text(text, encoding="utf-8")
            (tools / name).chmod(0o755)
        self.environment = dict(os.environ, PATH=f"{tools}{os.pathsep}{os.environ['PATH']}")

    def bundle(self, film: str, home: str, coast: str, widget_coast: str, app_plist: str, widget_plist: str):
        """A Longroad.app that has all a shipping build needs, its pictures and fonts a few bytes each."""
        for folder, name, plist, manifest in (
            (self.app, "Longroad", app_plist, "App"), (self.widget, "LongroadWidget", widget_plist, "Widget"),
        ):
            (folder / name).write_text("an executable that reads NSUserDefaults and systemUptime\n", encoding="utf-8")
            (folder / "Info.plist").write_text(plist, encoding="utf-8")
            shutil.copy(ROOT / manifest / "PrivacyInfo.xcprivacy", folder / "PrivacyInfo.xcprivacy")
            for font in set(FONT.findall(film)):
                (folder / f"{font}.ttf").write_text(font, encoding="utf-8")
        for folder, table, text in (
            (self.app, "drawn-home.json", home), (self.app, "coast.json", coast), (self.widget, "coast-widget.json", widget_coast),
        ):
            (folder / table).write_text(text, encoding="utf-8")
            for picture in PICTURE.findall(text):
                (folder / picture).write_text("a picture", encoding="utf-8")
        (self.widget / FILM.name).write_text(film, encoding="utf-8")
        shutil.copy(ROOT / "Widget" / "DrawnFigure" / NOTICE, self.widget / NOTICE)

    def small(self):
        self.bundle(
            small_film(), '{"clips": [{"file": "drawn-home-child-walk.frames"}]}', '{"layers": [{"file": "coast-bay-clear-day.webp"}]}',
            '{"layers": [{"file": "coast-widget-bay-clear-day.webp"}]}', info_plist(SMALL_FONTS), info_plist(SMALL_FONTS)
        )

    def check(self, configuration: str) -> tuple[int, list[str], str]:
        """The exit status, the findings without the configuration's name, and the last line."""
        done = subprocess.run(
            ["bash", str(HARNESS), "--app", str(self.app), configuration], env=self.environment, stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT, encoding="utf-8", check=False
        )
        lines = done.stdout.splitlines()
        findings = [line.replace(f"FAIL {configuration}: ", "") for line in lines if line.startswith("FAIL ")]
        return done.returncode, findings, lines[-1] if lines else ""

    @unittest.skipUnless(FILM.exists(), "the film is not baked yet: tools/widget-film writes the table and its fonts")
    def test_the_repositorys_own_tables_and_plists_are_clean_in_every_shipping_build(self):
        def text(path: str) -> str:
            return (ROOT / path).read_text(encoding="utf-8")

        self.bundle(
            text("Widget/DrawnFigure/drawn-film.json"), text("App/DrawnHome/drawn-home.json"), text("App/Coast/coast.json"),
            text("Widget/Coast/coast-widget.json"), text("App/Info.plist"), text("Widget/Info.plist")
        )
        for configuration in SHIPPING:
            self.assertEqual(self.check(configuration), (0, [], f"Release harness: clean ({configuration})"))

    def test_release_is_asked_for_everything_the_beta_is_asked_for(self):
        unregistered = info_plist(SMALL_FONTS[:1])
        missing = {
            "the table of his film": lambda: (self.widget / FILM.name).unlink(),
            "the walk of one age": lambda: (self.widget / FILM.name).write_text(small_film(("child", "old")), encoding="utf-8"),
            "a font in the widget": lambda: (self.widget / SMALL_FONTS[1]).unlink(),
            "a font's own name": lambda: (self.widget / SMALL_FONTS[1]).write_text("LRGroundC-Regular", encoding="utf-8"),
            "a font in the app": lambda: (self.app / SMALL_FONTS[1]).unlink(),
            "a font's line in the widget's Info.plist": lambda: (self.widget / "Info.plist").write_text(unregistered, encoding="utf-8"),
            "a font's line in the app's Info.plist": lambda: (self.app / "Info.plist").write_text(unregistered, encoding="utf-8"),
            "the drawn Home's table": lambda: (self.app / "drawn-home.json").unlink(),
            "a clip of the drawn Home": lambda: (self.app / "drawn-home-child-walk.frames").unlink(),
            "Home's coast": lambda: (self.app / "coast.json").unlink(),
            "a picture of Home's coast": lambda: (self.app / "coast-bay-clear-day.webp").unlink(),
            "the widget's coast": lambda: (self.widget / "coast-widget.json").unlink(),
            "the timer-font technique's notice": lambda: (self.widget / NOTICE).unlink(),
        }
        for what, remove in missing.items():
            with self.subTest(what):
                self.small()
                remove()
                release, beta = self.check("Release"), self.check("Beta")
                self.assertEqual(release[0], 1, what)
                self.assertNotEqual(release[1], [], what)
                self.assertEqual(release[:2], beta[:2], what)

    def test_the_testers_tools_are_internals_alone(self):
        self.small()
        with (self.widget / "LongroadWidget").open("a", encoding="utf-8") as executable:
            executable.write("DrawnFigureDiagnostic\n")
        self.assertEqual(self.check("Internal")[0], 0)
        release, beta = self.check("Release"), self.check("Beta")
        self.assertEqual((release[0], len(release[1])), (1, 1), release)
        self.assertEqual(release[:2], beta[:2])

    def test_a_debug_harness_is_refused_everywhere(self):
        self.small()
        with (self.app / "Longroad").open("a", encoding="utf-8") as executable:
            executable.write("DVUITest\n")
        for configuration in SHIPPING:
            status, findings, _ = self.check(configuration)
            self.assertEqual((status, len(findings)), (1, 1), findings)
            self.assertIn("DVUITest", findings[0])


if __name__ == "__main__":
    unittest.main()
