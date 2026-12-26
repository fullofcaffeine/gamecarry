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

  /**
   * The problems of one palette: the pairs that every `ui-hx` component
   * needs, and the pairs that only the GameCarry applications use.
   */
  public static function describe(name:String, palette:Palette):Array<String> {
    final found = [
      for (problem in Contrast.problems(palette))
        sentence(name, problem.pair, problem.ratio, problem.required)
    ];
    // GameCarry draws marks in the success and warning colors directly on
    // the window: the dot of the status bar, and the ring and the line of a
    // finished stage. A mark that carries meaning needs 3 to 1 (WCAG 1.4.11).
    final marks = [
      {name: "success", color: palette.success.text},
      {name: "warning", color: palette.warning.text}
    ];
    final backgrounds = [
      {name: "background", color: palette.background},
      {name: "surface", color: palette.surface},
      {name: "raised", color: palette.raised}
    ];
    for (mark in marks)
      for (back in backgrounds) {
        final ratio = Contrast.ratio(mark.color, back.color);
        if (ratio < MARK)
          found.push(sentence(name, '${mark.name} mark on ${back.name}', ratio, MARK));
      }
    return found;
  }

  static inline final MARK = 3.0;

  static function sentence(name:String, pair:String, ratio:Float, required:Float):String
    return '$name, $pair: the ratio is ${Math.round(ratio * 100) / 100}, and it must be $required or more.';
}
