#!/usr/bin/env python3
"""The names the simulator check relies on stay in step (20 November 2026, review B-40: the UI test copied the widgets' gallery
names from the source, and nothing failed when one changed): the UI test's widgets (UITests/WidgetSimCheckTests.swift) are
widgets' English gallery names (`DrawnFigureCopy.motionTestName`, `DrawnFigureCopy.prototypeName`: the prototype's in
Widget/DrawnFigure/DrawnFigureDiagnostic.swift since 20 November 2026, review W-2, until then WidgetCore's `WidgetCopy`; the
motion test's in Widget/DrawnFigure/MotionTestWidget.swift since 17 December 2026, when the test became the Internal build's
alone; the UI test target cannot import the widget), under the tags tools/widget-sim-check.sh expects; and the words the UI
test finds the widgets by (the diagnostic line's ▶ and ■, the motion test's "TEST") are the ones DrawnFigureDiagnostic writes.
On Linux, before a Mac round.

    python3 -I tools/widget-sim-check/tests/test_names.py
"""
from __future__ import annotations

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
UI_TEST = ROOT / "UITests" / "WidgetSimCheckTests.swift"
COPY = ROOT / "Widget" / "DrawnFigure" / "DrawnFigureDiagnostic.swift"
MOTION_TEST = ROOT / "Widget" / "DrawnFigure" / "MotionTestWidget.swift"
DIAGNOSTIC = COPY
SCRIPT = ROOT / "tools" / "widget-sim-check.sh"


def ui_test_widgets() -> list[tuple[str, str]]:
    source = UI_TEST.read_text()
    block = re.search(r"static let widgets: \[\(name: String, tag: String\)\] = \[(.*?)\n    \]", source, re.S)
    if block is None:
        raise AssertionError(f"{UI_TEST}: no `static let widgets` list")
    return re.findall(r'\(\s*"([^"]+)",\s*"([^"]+)"\s*\)', block.group(1))


def english_name(constant: str, source: Path = COPY) -> str:
    found = re.search(rf'static let {constant} = LocalizedCopy\(en: "([^"]+)"', source.read_text())
    if found is None:
        raise AssertionError(f"{source}: no {constant}")
    return found.group(1)


class Names(unittest.TestCase):

    def test_the_ui_tests_widgets_are_widgetcopys_names(self):
        self.assertEqual(ui_test_widgets(), [(english_name("motionTestName", MOTION_TEST), "motion-test"),
                                             (english_name("prototypeName"), "prototype")])

    def test_the_script_expects_the_ui_tests_tags(self):
        found = re.search(r'^WIDGETS="([^"]+)"$', SCRIPT.read_text(), re.M)
        self.assertIsNotNone(found, f"{SCRIPT}: no WIDGETS=")
        self.assertEqual(found.group(1).split(), [tag for _, tag in ui_test_widgets()])

    def test_the_words_the_ui_test_finds_the_widgets_by_are_written(self):
        ui_test = UI_TEST.read_text()
        diagnostic = DIAGNOSTIC.read_text()
        for word in ("▶", "■"):
            self.assertIn(f'contains("{word}")', ui_test)
            self.assertIn(f'en: "{word} ', diagnostic)
        self.assertIn('contains("TEST")', ui_test)
        self.assertIn('en: "TEST "', diagnostic)


if __name__ == "__main__":
    unittest.main(verbosity=1)
