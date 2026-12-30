package gamecarry.mobile;

import gamecarry.mobile.core.PhoneBackupTypes.PhoneProgram;

/**
 * The name of this build in a backup that the phone makes.
 *
 * Why: the manifest of a backup names the program that made it. Android hashes the installed package. Other targets use this source identity.
 *
 * What: the digest is the SHA-256 of the source that the Haxe compiler used:
 * each `.hx` file of the repository in the class path, the resources, and the
 * library pins in `haxe_libraries`. It changes when one of them changes. It is
 * not the digest of the installed package.
 *
 * How: a macro computes it while Haxe compiles.
 */
class AppProgram {
  /** The same value as `version` in `app.json`. A test compares them. */
  public static inline final VERSION = "0.0.0";

  public static final current:PhoneProgram = {version: VERSION, digest: "sha256:" + AppProgramMacro.sourceDigest()};
}
