package gamecarry.mobile.core;

import expohx.document.AppStorage;
import expohx.document.OfficialAppStorageHost;
import gamecarry.contracts.BundleManifest.BundlePlatform;
import gamecarry.contracts.TextDigest.installTextDigest;
import gamecarry.engine.archive.HaxeArchiveCodec;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProgram;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneResult;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProblem;
import genes.ts.Unknown;
import js.lib.Date;
import js.lib.Promise;
import tink.core.Future.FutureTrigger;
import tink.core.Outcome;

/** The one core of the running application. Every screen uses it, so two screens cannot write at once. */
class AppBackups {
  /** Android has the native module. An iPhone uses the slow Haxe code until it has one too. */
  static final native:Null<AndroidHost> = NativePlatform.OS == "android" ? ExpoModules.requireNativeModule("GameCarryNative") : null;

  public static final shared = new PhoneBackups({
    storage: new AppStorage(new OfficialAppStorageHost()),
    codec: native == null ? new HaxeArchiveCodec() : new NativeArchiveCodec(native),
    platform: NativePlatform.OS == "ios" ? BundlePlatform.Ios : BundlePlatform.Android,
    now: now,
    newId: newId,
    // The host draws and accepts input between two turns.
    pause: next -> haxe.Timer.delay(next, 0)
  });

  /** Android may otherwise send a generic VIEW intent right back to us. */
  public static function openWorld(address:String, mimeType:String):Promise<Void> {
    final module = native;
    return module == null ? Promise.reject("No Android host") : module.openFile(address, mimeType, "com.mojang.minecraftpe");
  }

  static var installed:Null<PhoneResult<PhoneProgram>> = null;

  /** Prepares the core at the start of the application, and deletes unfinished files. */
  public static function start():Void {
    final module = native;
    if (module != null)
      installTextDigest(text -> {
        final digest = module.textDigest(text);
        digest != null && ~/^sha256:[0-9a-f]{64}$/.match(digest) ? digest.substr("sha256:".length) : null;
      });
    // Each action does it again and reports a failure, so this result needs no screen.
    shared.start();
  }

  /**
   * The installed application, for `makeBackup`. The first call reads the
   * complete application file outside the thread of the screens.
   */
  @:keep
  public static function program():PhoneResult<PhoneProgram> {
    final known = installed;
    if (known != null)
      return known;
    final trigger = new FutureTrigger<Outcome<PhoneProgram, PhoneProblem>>();
    final module = native;
    if (module == null)
      trigger.trigger(Success(gamecarry.mobile.AppProgram.current));
    else
      module.program().then(value -> {
        trigger.trigger(Success({version: value.version, digest: value.digest}));
      }, (_:Unknown) -> {
        // The next call tries again.
        installed = null;
        trigger.trigger(Failure(StorageFailed));
      });
    installed = trigger.asFuture();
    return trigger.asFuture();
  }

  /** The time format of the contracts has no zeros at the end of the fraction. */
  static function now():String
    return ~/\.?0+Z$/.replace(new Date().toISOString(), "Z");

  /** The name of a record. It is no secret, so `Math.random` is enough. */
  static function newId(kind:String):String
    return '$kind-${StringTools.hex(Std.int(Date.now() / 1000)).toLowerCase()}-${part()}${part()}${part()}';

  static function part():String
    return StringTools.hex(Std.random(0x1000000), 6).toLowerCase();
}

private typedef AndroidHost = {
  > NativeByteWork,
  final openFile:(address:String, mimeType:String, targetPackage:String) -> Promise<Void>;
}

@:jsRequire("react-native", "Platform")
private extern class NativePlatform {
  static final OS:String;
}

private extern class ExpoModules {
  @:jsRequire("expo", "requireNativeModule")
  static function requireNativeModule(name:String):AndroidHost;
}
