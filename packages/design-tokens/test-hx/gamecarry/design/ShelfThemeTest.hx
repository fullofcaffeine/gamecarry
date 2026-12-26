package gamecarry.design;

import uihx.core.Theme.Palette;

/**
 * Proves that the contrast check of the Shelf theme can fail.
 *
 * A check that always passes protects nothing. So this test first requires
 * that both real palettes pass, and then gives the same check a palette with
 * text that a person cannot read.
 */
class ShelfThemeTest {
  static function main():Void {
    final problems = ShelfThemeCss.contrastProblems();
    if (problems.length > 0)
      fail("the Shelf theme must pass: " + problems.join(" "));

    final light = ShelfTheme.theme.light;
    final unreadable:Palette = {
      background: light.background,
      surface: light.surface,
      raised: light.raised,
      border: light.border,
      controlBorder: light.controlBorder,
      text: light.text,
      // Pale text on the pale window background.
      mutedText: light.border,
      accent: light.accent,
      onAccent: light.onAccent,
      focus: light.focus,
      success: light.success,
      warning: light.warning,
      danger: light.danger
    };
    final found = ShelfThemeCss.describe("control", unreadable);
    if (found.length != 3 || found[0].indexOf("mutedText on background") < 0)
      fail("a pale text color must be reported on each of the three backgrounds, but the check found: "
        + found.join(" "));

    // A pale green on its own pale surface passes no check. The component
    // pair fails, and the mark fails on each of the three backgrounds.
    final paleMark:Palette = {
      background: light.background,
      surface: light.surface,
      raised: light.raised,
      border: light.border,
      controlBorder: light.controlBorder,
      text: light.text,
      mutedText: light.mutedText,
      accent: light.accent,
      onAccent: light.onAccent,
      focus: light.focus,
      success: {text: light.success.surface, surface: light.success.surface},
      warning: light.warning,
      danger: light.danger
    };
    final marks = [
      for (problem in ShelfThemeCss.describe("control", paleMark))
        if (problem.indexOf("success mark on ") >= 0) problem
    ];
    if (marks.length != 3)
      fail("a pale success color must be reported as a mark on each of the three backgrounds, but the check found: "
        + marks.join(" "));

    final css = ShelfThemeCss.render();
    for (expected in [
      "--ui-background: #e9ecf8;",
      "--ui-background: #10142b;",
      "prefers-color-scheme: dark",
      ".ui-button"
    ])
      if (css.indexOf(expected) < 0)
        fail('the CSS must contain "$expected"');
    Sys.println("Shelf theme: the palettes pass, the control fails, and the CSS is complete.");
  }

  static function fail(message:String):Void {
    Sys.stderr().writeString('Shelf theme test: $message\n');
    Sys.exit(1);
  }
}
