package gamecarry.cli.bundle;

import js.Node;
import js.node.Crypto;
import js.node.Fs;

/**
 * Identifies the program that runs.
 *
 * Why: a bundle records which program made it. A version text does not prove
 * that, because two different builds can have the same version.
 *
 * What: the result is the SHA-256 of the complete program file, or `null`.
 *
 * How: GameCarry ships as one CommonJS file with all its code and its embedded
 * plugin definition. In that file, `__filename` is the path of the file itself.
 * The separate modules that the compiler writes for tests are ES modules and
 * have no `__filename`. One of them is not the complete program, so it gets no
 * digest, and a backup with it is refused.
 *
 * Limit: the digest does not cover Node itself. It also does not cover the
 * launcher, the small file with the name `gamecarry` that starts Node with
 * this program. The launcher is not loaded into the program, and it gives the
 * arguments to the program without a change.
 */
class ProgramIdentity {
  public static function digest():Null<String>
    return js.Syntax.typeof(Node.__filename) == "undefined"
      ? null
      : 'sha256:${Crypto.createHash("sha256").update(Fs.readFileSync(Node.__filename)).digest("hex")}';
}
