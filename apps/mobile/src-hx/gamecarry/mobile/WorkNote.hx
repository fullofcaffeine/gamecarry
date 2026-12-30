package gamecarry.mobile;

import expohx.document.AppStorage;
import expohx.document.AppStorage.AppFolder;
import haxe.io.Bytes;

/** One small interruption note. PhoneBackups owns all finished files and the rules for deleting them. */
class WorkNote {
  static inline final NOTES_FOLDER = "notes";
  static inline final WORK_NOTE = "work";

  final storage:AppStorage;

  public function new(storage:AppStorage)
    this.storage = storage;

  /** A failure changes nothing: the note is a help, and the work does not need it. */
  public function noteWork(fileName:String):Void
    switch notes() {
      case null:
      case folder:
        folder.discardUnfinished();
        folder.remove(WORK_NOTE);
        switch folder.create(WORK_NOTE) {
          case Done(file):
            if (file.append(Bytes.ofString(fileName)) == null)
              file.finish();
            file.discard();
          case Failed(_):
        }
    }

  public function clearWork():Void
    switch notes() {
      case null:
      case folder: folder.remove(WORK_NOTE);
    }

  /** The file name of work that did not end, and deletes the note. `null`: no work was stopped. */
  public function takeNote():Null<String> {
    final folder = notes();
    if (folder == null || !folder.has(WORK_NOTE))
      return null;
    final name = switch folder.openRead(WORK_NOTE) {
      case Done(reader):
        // A name has at most 255 bytes. A longer note is not from this program.
        final text = reader.sizeBytes <= 1024 ? switch reader.read(0, Std.int(reader.sizeBytes)) {
          case Done(bytes): bytes.toString();
          case Failed(_): "";
        } : "";
        reader.close();
        text;
      case Failed(_): "";
    };
    folder.remove(WORK_NOTE);
    return name;
  }

  function notes():Null<AppFolder>
    return switch storage.folder(NOTES_FOLDER) {
      case Done(folder): folder;
      case Failed(_): null;
    };
}
