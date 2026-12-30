package gamecarry.mobile.core;

import js.lib.Promise;
import js.lib.Uint8Array;

/**
 * The native module in `apps/mobile/modules/gamecarry-native`. Android has it.
 * An iPhone does not have it yet.
 */
typedef NativeByteWork = {
  /** `null` for a text that is not valid Unicode. */
  final textDigest:(text:String) -> Null<String>;

  final openDigest:Void->NativeDigest;
  final openEntry:(method:Int, limitBytes:Float, keepContent:Bool) -> NativeEntryReader;

  /** The version and the SHA-256 of the installed application file. */
  final program:Void->Promise<{final version:String; final digest:String;}>;
}

typedef NativeDigest = {
  final update:(bytes:Uint8Array) -> Void;
  final finish:Void->String;
}

typedef NativeEntryReader = {
  final write:(packed:Uint8Array) -> NativeEntryState;
  final resume:Void->NativeEntryState;

  /** `null` when the compressed data has no end. */
  final finish:Void->Null<String>;

  final sizeBytes:Void->Float;
  final crc32:Void->Int;
  final content:Void->Null<Uint8Array>;
  final close:Void->Void;
}

/** What the native reader needs next. The numbers are in `EntryReader` in Kotlin. */
enum abstract NativeEntryState(Int) {
  final NeedsInput = 0;
  final HasMore = 1;
  final Refused = 2;
}
