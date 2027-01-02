#!/usr/bin/env python3
"""The names the simulator check relies on stay in step (20 November 2026, review B-40: the UI test copied the widgets' gallery
names from the source, and nothing failed when one changed): the UI test's widgets (UITests/WidgetSimCheckTests.swift) are the
widgets' English gallery names, under the tags tools/widget-sim-check.sh expects (the UI test target cannot import the widget):
the touch test's is `TouchTestCopy.name` in Widget/DrawnFigure/TouchTestWidget.swift (the Internal build's alone), and the drawn
widget's is the Hillside Walker's own, WidgetCore's `WidgetCopy.displayName` (its tag stays `prototype`, as its kind does). That name
finds one widget only because the painted scene's widget offers no Home Screen size
(`SceneWidget.families`), which is checked here too. What the UI test finds the two pictures by, and the answer to a
touch, are what DrawnFilmDiagnostic writes; the sentence the touch test's label begins with is held to the widget's own words by
Tests/WidgetCoreTests/WidgetFactsTests.swift (`theTouchTestsMorning`), and the places it touches to his by
Tests/SceneRenderingTests/SceneTouchPlaceTests.swift (`theSimulatorsTouches`). Since 2 January 2027 also what the movies need: the third UI test
picks by the launch argument and finds its pick by the words the widget and the app have for it, and recording.py knows the widgets, the lines of their
log and the engine's few numbers. On Linux, before a Mac round.

    python3 -I tools/widget-sim-check/tests/test_names.py
"""
from __future__ import annotations

import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools" / "widget-sim-check"))
import recording  # noqa: E402

UI_TEST = ROOT / "UITests" / "WidgetSimCheckTests.swift"
WIDGET_COPY = ROOT / "Sources" / "WidgetCore" / "WidgetCopy.swift"
TOUCH_TEST = ROOT / "Widget" / "DrawnFigure" / "TouchTestWidget.swift"
DRAWN_WIDGET = ROOT / "Widget" / "DrawnFigure" / "DrawnFigureWidget.swift"
SCENE_WIDGET = ROOT / "Widget" / "SceneWidget.swift"
DIAGNOSTIC = ROOT / "Widget" / "DrawnFigure" / "DrawnFilmDiagnostic.swift"
SCRIPT = ROOT / "tools" / "widget-sim-check.sh"
APP_ROW = ROOT / "App" / "Home" / "DrawnFigure.swift"
ENGINE = ROOT / "Sources" / "WidgetCore"
RATES = ROOT / "Widget" / "DrawnFigure" / "TextRates.swift"
LINES_TEST = ROOT / "Tests" / "WidgetCoreTests" / "DrawnFilmLifeTests.swift"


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


def scene_families() -> list[str]:
    """The sizes `SceneWidget` offers: one list, the same in every build (D-UI-34)."""
    found = re.findall(r"^\s*static var families: \[WidgetFamily\] \{ \[([^\]]*)\] \}$", SCENE_WIDGET.read_text(), re.M)
    if len(found) != 1:
        raise AssertionError(f"{SCENE_WIDGET}: {len(found)} lists `static var families`, not one")
    return [family.strip() for family in found[0].split(",")]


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

    def test_the_drawn_widget_is_the_only_hillside_walker_in_the_home_screen_gallery(self):
        # The painted scene's widget shows the same name: in the build this check films, it must offer no Home Screen size, or
        # the gallery would have two widgets under one name and the UI test could add the still one.
        families = scene_families()
        self.assertTrue(families, "the scene widget offers no size at all")
        self.assertEqual([family for family in families if not family.startswith(".accessory")], [])
        self.assertIn(".supportedFamilies(Self.families)", SCENE_WIDGET.read_text())
        names = [name for name, _ in ui_test_widgets()]
        self.assertEqual(len(names), len(set(names)), "two widgets under one gallery name")

    def test_the_script_expects_the_ui_tests_tags(self):
        found = re.search(r'^WIDGETS="([^"]+)"$', SCRIPT.read_text(), re.M)
        self.assertIsNotNone(found, f"{SCRIPT}: no WIDGETS=")
        tags = [tag for _, tag in ui_test_widgets()]
        self.assertEqual(found.group(1).split(), tags)

    def test_the_words_the_ui_test_finds_the_widgets_by_are_written(self):
        ui_test = UI_TEST.read_text()
        diagnostic = DIAGNOSTIC.read_text()
        for word in ("▶", "■"):
            self.assertIn(f'contains("{word}")', ui_test)
            self.assertIn(f'en: "{word} ', diagnostic)
        answers = re.search(r'static let answers = "([^"]+)"', ui_test).group(1)
        self.assertIn(f'en: "{answers}\\(row)"', diagnostic)
        picked = re.search(r'static let picked = "([^"]+)"', ui_test).group(1)
        self.assertIn(f'en: "{picked}\\(pick.rawValue)"', diagnostic)

    def test_the_third_ui_tests_pick(self):
        ui_test = UI_TEST.read_text()
        key = re.search(r'static let key = "(LongroadDrawnFigureClip)"', DIAGNOSTIC.read_text()).group(1)
        self.assertIn(f'static let pick = "-{key}"', ui_test)
        app = APP_ROW.read_text()
        self.assertIn(f'static let key = "{key}"', app)
        # (Out of the arguments themselves: nothing here may look into the app's own defaults, DeletionGuardTests.)
        self.assertIn('arguments.firstIndex(of: "-" + Self.key)', app)
        # Everybody for everybody, and both layers it leaves out.
        self.assertEqual(re.search(r'static let ages: \[String\] = \[(.*?)\]', app).group(1), ", ".join(f'"{age}"' for age in recording.AGES))
        layers = re.search(r"static let layers: \[String\] = \[(.*?)\]", app).group(1)
        for layer in ("off.people", "off.ink"):
            self.assertIn(f'"{layer}"', layers)
        self.assertIn("run_ui_test testFilmTheScenes ", SCRIPT.read_text())
        for name in ("LONGROAD_WIDGET_SCENES", "LONGROAD_WIDGET_QUIET"):
            self.assertIn(f'asked("{name}")', ui_test)
            self.assertIn(f"export TEST_RUNNER_{name}\n", SCRIPT.read_text())

    def test_the_texts_that_change_by_themselves(self):
        """The lines the widget writes are those the judge counts, one for one from the top."""
        source = RATES.read_text()
        body = re.search(r"var body: some View \{(.*?)\n    \}\n", source, re.S).group(1)
        lines = re.findall(r"^            line\((\w+)", body, re.M)
        self.assertEqual(len(lines), len(recording.RATES))
        self.assertIn(f"static let lines: CGFloat = {len(lines)}\n", source)
        for written, named in zip(lines, recording.RATES):
            text = {"Text": "timer", "tenTimers": "timer"}.get(written, written.split("In")[0])
            self.assertIn(text, named, written)
        self.assertTrue(source.startswith("#if LONGROAD_MOTION_TEST\n") and source.endswith("#endif\n"), "in the Internal build alone")
        pick = re.search(r'static let triesRates = "([^"]+)"', (ENGINE / "DrawnFilmPick.swift").read_text()).group(1)
        self.assertIn(f'"{pick}:', recording.__loader__.get_source("recording"))

    def test_what_the_judge_of_the_movies_knows(self):
        kinds = [re.search(r'static let kind = "([^"]+)"', source.read_text()).group(1) for source in (DRAWN_WIDGET, TOUCH_TEST)]
        self.assertEqual(recording.WIDGETS, {"prototype": kinds[0] + ".small", "touch-test": kinds[1] + ".small", "medium": kinds[0] + ".medium"})
        self.assertIn('logger.notice("entry \\(widget.full, privacy: .public) \\(line, privacy: .public)")', DIAGNOSTIC.read_text())
        # The very lines the engine's own test expects of it.
        lines = re.search(r"DrawnFilmEntry\.lines\(entries\) == \[\n(.*?)\n        \]\)", LINES_TEST.read_text(), re.S).group(1)
        said = re.findall(r'"([^"]+)"', lines)
        given = recording.timelines("\n".join(f"x] entry {kinds[0]}.small {line}" for line in said))[kinds[0] + ".small"]
        self.assertEqual([[entry.shows for entry in one] for one in given], [["film", "change", "still", "nobody"]])
        self.assertEqual([entry.same for entry in given[0]], [False, True, False, True])
        numbers = {name: re.search(rf"static let {name} = (\d+)\n", (ENGINE / file).read_text()).group(1)
                   for name, file in (("playsAfter", "DrawnFilmLife.swift"), ("rests", "DrawnFilmChange.swift"), ("quiet", "DrawnFilm+Problems.swift"))}
        self.assertEqual(numbers, {"playsAfter": f"{recording.LEAD * 10:.0f}", "rests": str(recording.RESTS), "quiet": str(recording.QUIET)})


if __name__ == "__main__":
    unittest.main(verbosity=1)
