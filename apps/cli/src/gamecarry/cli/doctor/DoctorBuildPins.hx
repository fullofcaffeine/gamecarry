package gamecarry.cli.doctor;

#if macro
import haxe.Json;
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.io.Path;
import sys.io.File;
#end

/** Embeds reviewed build provenance without requiring developer tools at runtime. */
class DoctorBuildPins {
  macro public static function current():Expr {
    final configPath = Path.normalize(Path.join([Sys.getCwd(), "../../config/toolchain.json"]));
    Context.registerModuleDependency(Context.getLocalModule(), configPath);
    final pins:Dynamic = Json.parse(File.getContent(configPath));
    final node:String = pins.node;
    final pnpm:String = pins.pnpm;
    final haxeVersion:String = pins.haxe;
    final lix:String = pins.lix;
    final typescript:String = pins.typescript;
    final genesVersion:String = pins.genes.version;
    final genesRevision:String = pins.genes.revision;
    final tinkCliVersion:String = pins.tinkCli.version;
    final tinkCliRevision:String = pins.tinkCli.revision;
    return macro {
      node: $v{node},
      pnpm: $v{pnpm},
      haxe: $v{haxeVersion},
      lix: $v{lix},
      typescript: $v{typescript},
      genes: {version: $v{genesVersion}, revision: $v{genesRevision}},
      tinkCli: {version: $v{tinkCliVersion}, revision: $v{tinkCliRevision}}
    };
  }
}
