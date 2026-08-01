package gamecarry.landing;

import genes.react.Element;
import genes.react.JSX.*;
import genes.ts.Imports;

/** Build-time host for the Haxe-authored public landing page. */
@:jsx_inline_markup
class PrerenderMain {
  static function main():Void {
    final output = Sys.args()[0];
    if (output == null || output == "")
      throw "Expected the pre-render output path";

    final renderToString:Element->String = Imports.namedImport("react-dom/server", "renderToString");
    final Page:Void->Element = LandingPage.Component;
    final body = renderToString(<Page />);
    final html = '<!doctype html>\n'
      + '<html lang="en">\n'
      + '<head>\n'
      + '  <meta charset="UTF-8" />\n'
      + '  <meta name="viewport" content="width=device-width, initial-scale=1.0" />\n'
      + '  <meta name="description" content="GameCarry creates verifiable game archives you can keep locally, move between devices, or store wherever you trust." />\n'
      + '  <title>GameCarry · Carry the world. Keep the proof.</title>\n'
      + '  <link rel="stylesheet" href="../src/styles.css" />\n'
      + '</head>\n'
      + '<body>' + body + '\n'
      + '  <script type="module" src="../src-gen/client/index.tsx"></script>\n'
      + '</body>\n'
      + '</html>\n';

    final separator = output.lastIndexOf("/");
    if (separator > 0)
      NodeFs.mkdirSync(output.substr(0, separator), {recursive: true});
    NodeFs.writeFileSync(output, html, "utf8");
  }
}
