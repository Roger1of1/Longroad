#!/usr/bin/env python3
"""The names the simulator check relies on stay in step (20 November 2026, review B-40: the UI test copied the widgets' gallery
names from the source, and nothing failed when one changed): the UI test's widgets (UITests/WidgetSimCheckTests.swift) are the
widgets' English gallery names, under the tags tools/widget-sim-check.sh expects (the UI test target cannot import the widget):
the touch test's is `TouchTestCopy.name` in Widget/DrawnFigure/TouchTestWidget.swift (the Internal build's alone), and the drawn
widget's is the Hillside Walker's own, WidgetCore's `WidgetCopy.displayName` (its tag stays `prototype`, as its kind does). That name
finds one widget only because the painted scene's widget offers no Home Screen size in the builds that have the drawn one
(`SceneWidget.families` under LONGROAD_FREE), which is checked here too. What the UI test finds the two pictures by, and the answer to a
touch, are what DrawnFigureDiagnostic writes; the sentence the touch test's label begins with is held to the widget's own words by
Tests/WidgetCoreTests/WidgetFactsTests.swift (`theTouchTestsMorning`), and the places it touches to his by
Tests/SceneRenderingTests/SceneTouchPlaceTests.swift (`theSimulatorsTouches`). On Linux, before a Mac round.

    python3 -I tools/widget-sim-check/tests/test_names.py
"""
from __future__ import annotations

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
UI_TEST = ROOT / "UITests" / "WidgetSimCheckTests.swift"
WIDGET_COPY = ROOT / "Sources" / "WidgetCore" / "WidgetCopy.swift"
TOUCH_TEST = ROOT / "Widget" / "DrawnFigure" / "TouchTestWidget.swift"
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
        self.assertEqual(ui_test_widgets(), [(english_name("name", TOUCH_TEST), "touch-test"),
                                             (english_name("displayName", WIDGET_COPY), "prototype")])

    def test_each_widget_shows_the_name_the_ui_test_looks_for(self):
        self.assertIn(".configurationDisplayName(TouchTestCopy.name.text(WidgetLanguage.current))", TOUCH_TEST.read_text())
        self.assertIn(".configurationDisplayName(WidgetCopy.displayName.text(WidgetLanguage.current))", DRAWN_WIDGET.read_text())

    def test_the_script_counts_the_ui_tests_touches(self):
        script = SCRIPT.read_text()
        self.assertIn("run_ui_test testTouchHim ", script)
        ui_test = UI_TEST.read_text()
        self.assertIn("func testTouchHim()", ui_test)
        # The touches he answers, and the ones that open the app: each logs one `TOUCHED <what> ok`.
        answering = re.search(r"for \(row, what\) in \[(.*?)\] \{", ui_test)
        self.assertIsNotNone(answering, f"{UI_TEST}: no list of the touches he answers")
        touches = len(re.findall(r'\(\d+, "[a-z-]+"\)', answering.group(1))) + len(re.findall(r"opensTheApp\(app, touching:", ui_test))
        self.assertEqual(re.search(r"^TOUCHES=(\d+)$", script, re.M).group(1), str(touches))

    def test_the_ways_he_is_taken_apart_are_read_as_they_are_written(self):
        # `TouchKindsView`'s label, "KINDS <columns> <rows> <a name each> LAST <milliseconds> <name>", is what the UI test reads, and how the
        # small picture is drawn it reads after " KIND " in that one's.
        kinds, ui_test = TOUCH_TEST.read_text(), UI_TEST.read_text()
        self.assertIn("run_ui_test testTouchKinds ", SCRIPT.read_text())
        self.assertIn("func testTouchKinds()", ui_test)
        self.assertIn('static let kindsLabel = "KINDS "', ui_test)
        self.assertIn('"KINDS \\(columns) \\(rows) " + TouchKind.allCases.map(\\.rawValue).joined(separator: " ") + " LAST " + '
                      "TouchKindRecord.last", kinds)
        self.assertIn('return "\\(milliseconds) \\(picked.rawValue)"', kinds)
        label = re.search(r'static let touchTestLabel = "([^"]+)"', ui_test).group(1)
        self.assertIn(f'private var name: String {{ "{label}. KIND " + kind.rawValue }}', kinds)
        self.assertIn('label.range(of: " KIND ")', ui_test)
        cases = re.findall(r"^    case (\w+)(?: = \"([^\"]+)\")?$", kinds, re.M)
        names = [value or case for case, value in cases]
        self.assertEqual(names[0], "as-he-is")
        self.assertIn('else { return "as-he-is" }', ui_test, "the widget itself says no kind")
        self.assertEqual(len(names), len(set(names)))
        columns, rows = (int(re.search(rf"static let {what} = (\d+)$", kinds, re.M).group(1)) for what in ("columns", "rows"))
        self.assertEqual(len(names), columns * rows)
        for name in names:
            self.assertRegex(name, r"^[a-z-]+$", "one word, as tools/widget-sim-check.sh reads a name")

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
        tags = [tag for _, tag in ui_test_widgets()]
        self.assertEqual(found.group(1).split(), tags)
        self.assertIn(re.search(r'^WAITING="([^"]+)"$', SCRIPT.read_text(), re.M).group(1), tags)

    def test_the_words_the_ui_test_finds_the_widgets_by_are_written(self):
        ui_test = UI_TEST.read_text()
        diagnostic = DIAGNOSTIC.read_text()
        for word in ("▶", "■"):
            self.assertIn(f'contains("{word}")', ui_test)
            self.assertIn(f'en: "{word} ', diagnostic)
        answers = re.search(r'static let answers = "([^"]+)"', ui_test).group(1)
        self.assertIn(f'en: "{answers}\\(row)"', diagnostic)


if __name__ == "__main__":
    unittest.main(verbosity=1)
