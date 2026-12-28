package gamecarry.mobile.core;

import expohx.document.AppStorage;
import expohx.document.OfficialAppStorageHost;
import gamecarry.contracts.BundleManifest.BundlePlatform;
import gamecarry.engine.archive.HaxeArchiveCodec;
import js.lib.Date;

/** The one core of the running application. Every screen uses it, so two screens cannot write at once. */
class AppBackups {
  public static final shared = new PhoneBackups({
    storage: new AppStorage(new OfficialAppStorageHost()),
    // Decision 0015: a native codec must replace it before a release.
    codec: new HaxeArchiveCodec(),
    platform: NativePlatform.OS == "ios" ? BundlePlatform.Ios : BundlePlatform.Android,
    now: now,
    newId: newId,
    // The host draws and accepts input between two turns.
    pause: next -> haxe.Timer.delay(next, 0)
  });

  /** The time format of the contracts has no zeros at the end of the fraction. */
  static function now():String
    return ~/\.?0+Z$/.replace(new Date().toISOString(), "Z");

  /** The name of a record. It is no secret, so `Math.random` is enough. */
  static function newId(kind:String):String
    return '$kind-${StringTools.hex(Std.int(Date.now() / 1000)).toLowerCase()}-${part()}${part()}${part()}';

  static function part():String
    return StringTools.hex(Std.random(0x1000000), 6).toLowerCase();
}

@:jsRequire("react-native", "Platform")
private extern class NativePlatform {
  static final OS:String;
}
