#!/usr/bin/env python3
"""The names the simulator check relies on stay in step (20 November 2026, review B-40: the UI test copied the widgets' gallery
names from the source, and nothing failed when one changed): the UI test's widgets (UITests/WidgetSimCheckTests.swift) are the
widgets' English gallery names, under the tags tools/widget-sim-check.sh expects (the UI test target cannot import the widget):
the motion test's is `MotionTestCopy.name` in Widget/DrawnFigure/MotionTestWidget.swift (there since 17 December 2026, when the
test became the Internal build's alone), and the drawn widget's is the Hillside Walker's own, WidgetCore's
`WidgetCopy.displayName`, since 18 December 2026 (Roger: "只留会动的"; until then a name of its own, "Longroad — drawn figure
(prototype)"; its tag stays `prototype`, as its kind does). That name finds one widget only because the painted scene's widget
offers no Home Screen size in the builds that have the drawn one (`SceneWidget.families` under LONGROAD_FREE), which is checked
here too. Since 25 December 2026 (D-UI-25) also the words test's, `WordsTestCopy.name` in Widget/DrawnFigure/WordsTestWidget.swift,
which the second UI test places and touches; the two sentences that test looks for are held to the widget's own words by
Tests/WidgetCoreTests/WidgetFactsTests.swift (`theWordsTestsMorning`). And the words the UI test finds the widgets by (the diagnostic line's ▶ and ■, the motion test's "TEST") are the ones
DrawnFigureDiagnostic writes. On Linux, before a Mac round.

    python3 -I tools/widget-sim-check/tests/test_names.py
"""
from __future__ import annotations

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
UI_TEST = ROOT / "UITests" / "WidgetSimCheckTests.swift"
WIDGET_COPY = ROOT / "Sources" / "WidgetCore" / "WidgetCopy.swift"
MOTION_TEST = ROOT / "Widget" / "DrawnFigure" / "MotionTestWidget.swift"
WORDS_TEST = ROOT / "Widget" / "DrawnFigure" / "WordsTestWidget.swift"
DRAWN_WIDGET = ROOT / "Widget" / "DrawnFigure" / "DrawnFigureWidget.swift"
SCENE_WIDGET = ROOT / "Widget" / "SceneWidget.swift"
DIAGNOSTIC = ROOT / "Widget" / "DrawnFigure" / "DrawnFigureDiagnostic.swift"
SCRIPT = ROOT / "tools" / "widget-sim-check.sh"


def ui_test_widgets() -> list[tuple[str, str]]:
    source = UI_TEST.read_text()
    block = re.search(r"static let widgets: \[\(name: String, tag: String\)\] = \[(.*?)\n    \]", source, re.S)
    if block is None:
        raise AssertionError(f"{UI_TEST}: no `static let widgets` list")
    return re.findall(r'\(\s*"([^"]+)",\s*"([^"]+)"\s*\)', block.group(1))


def english_name(constant: str, source: Path) -> str:
    found = re.search(rf'static let {constant} = LocalizedCopy\(en: "([^"]+)"', source.read_text())
    if found is None:
        raise AssertionError(f"{source}: no {constant}")
    return found.group(1)


def free_build_families() -> list[str]:
    """The sizes `SceneWidget` offers in the Internal and Beta builds: the list under `#if LONGROAD_FREE`."""
    found = re.search(r"#if LONGROAD_FREE\n(?:\s*///[^\n]*\n)*\s*static var families: \[WidgetFamily\] \{ \[([^\]]*)\] \}\n\s*#else",
                      SCENE_WIDGET.read_text())
    if found is None:
        raise AssertionError(f"{SCENE_WIDGET}: no `static var families` under `#if LONGROAD_FREE`")
    return [family.strip() for family in found.group(1).split(",")]


class Names(unittest.TestCase):

    def test_the_ui_tests_widgets_are_the_gallery_names(self):
        self.assertEqual(ui_test_widgets(), [(english_name("name", MOTION_TEST), "motion-test"),
                                             (english_name("displayName", WIDGET_COPY), "prototype")])

    def test_each_widget_shows_the_name_the_ui_test_looks_for(self):
        self.assertIn(".configurationDisplayName(MotionTestCopy.name.text(WidgetLanguage.current))", MOTION_TEST.read_text())
        self.assertIn(".configurationDisplayName(WidgetCopy.displayName.text(WidgetLanguage.current))", DRAWN_WIDGET.read_text())

    def test_the_touched_widget_is_the_words_test(self):
        found = re.search(r'static let wordsTest = "([^"]+)"', UI_TEST.read_text())
        self.assertIsNotNone(found, f"{UI_TEST}: no wordsTest")
        self.assertEqual(found.group(1), english_name("name", WORDS_TEST))
        self.assertIn(".configurationDisplayName(WordsTestCopy.name.text(WidgetLanguage.current))", WORDS_TEST.read_text())
        self.assertNotIn(found.group(1), [name for name, _ in ui_test_widgets()], "a widget of its own in the gallery")

    def test_the_script_counts_the_ui_tests_touches(self):
        script = SCRIPT.read_text()
        self.assertIn("run_ui_test testTouchTheWords ", script)
        ui_test = UI_TEST.read_text()
        self.assertIn("func testTouchTheWords()", ui_test)
        # The touches that answer, and the ones that open the app: each logs one `TOUCHED <what> ok`.
        answering = re.search(r"for \(what, place\) in \[(.*?)\] \{", ui_test)
        self.assertIsNotNone(answering, f"{UI_TEST}: no list of the touches that answer")
        touches = len(re.findall(r'\("[a-z-]+", \w+\)', answering.group(1))) + len(re.findall(r"opensTheApp\(app, touching:", ui_test))
        self.assertEqual(re.search(r"^TOUCHES=(\d+)$", script, re.M).group(1), str(touches))

    def test_the_drawn_widget_is_the_only_hillside_walker_in_the_home_screen_gallery(self):
        # The painted scene's widget shows the same name: in the build this check films, it must offer no Home Screen size, or
        # the gallery would have two widgets under one name and the UI test could add the still one.
        families = free_build_families()
        self.assertTrue(families, "the scene widget offers no size at all in the Internal and Beta builds")
        self.assertEqual([family for family in families if not family.startswith(".accessory")], [])
        self.assertIn(".supportedFamilies(Self.families)", SCENE_WIDGET.read_text())
        names = [name for name, _ in ui_test_widgets()]
        self.assertEqual(len(names), len(set(names)), "two widgets under one gallery name")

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
