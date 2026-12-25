package gamecarry.design;

import uihx.core.Contrast;
import uihx.core.Theme.Palette;
import uihx.dom.UiStyles;

/**
 * Checks the Shelf theme and writes it as one CSS file.
 *
 * Why: the desktop page allows only style sheets from its own files. So the
 * theme must become a file at build time, and not a style element at run time.
 * A color pair that is hard to read must stop the build.
 *
 * How: run it with the Haxe interpreter. With one argument it writes the file:
 * `haxe -lib ui-hx -cp src-hx --run gamecarry.design.ShelfThemeCss out.css`.
 * Without an argument it only checks the contrast.
 */
class ShelfThemeCss {
  static function main():Void {
    final problems = contrastProblems();
    if (problems.length > 0) {
      for (problem in problems)
        Sys.stderr().writeString('Shelf theme: $problem\n');
      Sys.exit(1);
    }
    final arguments = Sys.args();
    if (arguments.length == 0) {
      Sys.println("Shelf theme: light and dark pass the contrast check.");
      return;
    }
    final folder = haxe.io.Path.directory(arguments[0]);
    if (folder != "")
      sys.FileSystem.createDirectory(folder);
    sys.io.File.saveContent(arguments[0], render());
  }

  /** The complete CSS: the colors of both appearances and the `ui-hx` rules. */
  public static function render():String
    return "/* Generated from gamecarry.design.ShelfTheme. Do not edit. */\n"
      + UiStyles.render(ShelfTheme.theme);

  /** One sentence for each color pair that fails WCAG 2.2 AA. */
  public static function contrastProblems():Array<String>
    return describe("light", ShelfTheme.theme.light)
      .concat(describe("dark", ShelfTheme.theme.dark));

  public static function describe(name:String, palette:Palette):Array<String>
    return [
      for (problem in Contrast.problems(palette))
        '$name, ${problem.pair}: the ratio is ${Math.round(problem.ratio * 100) / 100}, and it must be ${problem.required} or more.'
    ];
}
