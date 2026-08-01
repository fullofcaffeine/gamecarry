package gamecarry.hxrpc.proof;

import gamecarry.hxrpc.proof.ArchiveTypes.ArchiveSummary;
import gamecarry.hxrpc.proof.ArchiveTypes.ListArchivesInput;
import gamecarry.hxrpc.proof.ArchiveTypes.ListArchivesOutput;
import gamecarry.hxrpc.proof.ArchiveTypes.RenameArchiveInput;
import gamecarry.hxrpc.proof.ArchiveTypes.RenameArchiveOutput;

/** Runtime validation at both sides of the untrusted RPC transport. */
class ArchiveCodec {
  public static function listInput(value:Dynamic):ListArchivesInput {
    final object = expectObject(value, "$input");
    return {ownerId: nonEmptyString(object, "ownerId", "$input")};
  }

  public static function listOutput(value:Dynamic):ListArchivesOutput {
    final object = expectObject(value, "$output");
    final rawArchives:Dynamic = required(object, "archives", "$output");
    if (!Std.isOfType(rawArchives, Array))
      reject("type.array", "$output.archives", "Expected an array.");

    final archives = new Array<ArchiveSummary>();
    final values:Array<Dynamic> = cast rawArchives;
    for (index in 0...values.length)
      archives.push(archive(values[index], '$$output.archives[$index]'));
    return {archives: archives};
  }

  public static function renameInput(value:Dynamic):RenameArchiveInput {
    final object = expectObject(value, "$input");
    return {
      ownerId: nonEmptyString(object, "ownerId", "$input"),
      archiveId: nonEmptyString(object, "archiveId", "$input"),
      displayName: boundedDisplayName(object, "displayName", "$input")
    };
  }

  public static function renameOutput(value:Dynamic):RenameArchiveOutput {
    final object = expectObject(value, "$output");
    return {archive: archive(required(object, "archive", "$output"), "$output.archive")};
  }

  static function archive(value:Dynamic, path:String):ArchiveSummary {
    final object = expectObject(value, path);
    final verifiedValue:Dynamic = required(object, "verified", path);
    if (!Std.isOfType(verifiedValue, Bool))
      reject("type.bool", '$path.verified', "Expected a boolean.");
    return {
      id: nonEmptyString(object, "id", path),
      displayName: boundedDisplayName(object, "displayName", path),
      verified: cast verifiedValue
    };
  }

  static function expectObject(value:Dynamic, path:String):Dynamic {
    if (value == null || !Reflect.isObject(value) || Std.isOfType(value, Array))
      reject("type.object", path, "Expected an object.");
    return value;
  }

  static function required(object:Dynamic, field:String, path:String):Dynamic {
    if (!Reflect.hasField(object, field))
      reject("field.required", '$path.$field', "Required field is missing.");
    return Reflect.field(object, field);
  }

  static function nonEmptyString(object:Dynamic, field:String, path:String):String {
    final value:Dynamic = required(object, field, path);
    if (!Std.isOfType(value, String))
      reject("type.string", '$path.$field', "Expected a string.");
    final text:String = cast value;
    if (StringTools.trim(text).length == 0)
      reject("string.empty", '$path.$field', "Expected a non-empty string.");
    return text;
  }

  static function boundedDisplayName(object:Dynamic, field:String, path:String):String {
    final value = nonEmptyString(object, field, path);
    if (value.length > 80)
      reject("string.tooLong", '$path.$field', "Expected at most 80 characters.");
    return value;
  }

  static function reject(code:String, path:String, message:String):Dynamic
    throw new HxRpcValidationError(code, path, message);
}
