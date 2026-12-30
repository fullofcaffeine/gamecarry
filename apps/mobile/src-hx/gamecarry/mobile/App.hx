package gamecarry.mobile;

import expohx.document.AppStorage;
import expohx.document.DocumentTypes.LocalDocument;
import expohx.document.ExpoDocuments.official;
import expohx.document.OfficialAppStorageHost;
import gamecarry.mobile.core.AppBackups;
import gamecarry.mobile.core.PhoneBackupTypes.CheckedBackup;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProblem;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneResult;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneWork;
import gamecarry.mobile.flow.PhoneFlow;
import gamecarry.mobile.flow.PhoneFlow.BackupFacts;
import gamecarry.mobile.flow.PhoneFlow.Event;
import gamecarry.mobile.flow.PhoneFlow.FileFacts;
import gamecarry.mobile.flow.PhoneFlow.Job;
import gamecarry.mobile.flow.PhoneFlow.JobResult;
import gamecarry.mobile.flow.PhoneFlow.Model;
import gamecarry.mobile.native.Native.BackButton;
import gamecarry.mobile.native.Native.BackEvent;
import gamecarry.mobile.native.Native.LinkEvent;
import gamecarry.mobile.native.Native.Links;
import gamecarry.mobile.native.Native.NativeHooks;
import gamecarry.mobile.native.Native.SafeArea;
import gamecarry.mobile.ui.PhoneScreens;
import gamecarry.mobile.ui.PhoneScreens.Wish;
import genes.react.Element;
import genes.react.JSX.*;
import genes.react.React.deps;
import genes.react.React.useEffect;
import genes.react.React.useRef;
import genes.react.React.useState;
import genes.ts.Unknown;
import tink.core.Future;
import tink.core.Outcome;

private typedef File = FileFacts<LocalDocument>;
private typedef Backup = BackupFacts<LocalDocument, CheckedBackup>;
private typedef AppModel = Model<LocalDocument, CheckedBackup>;
private typedef AppEvent = Event<LocalDocument, CheckedBackup>;

/** The root. The part below it reads the system bars, and that needs this provider. */
@:genes.reactComponent
function App():Element
  return <SafeArea><PhoneApp /></SafeArea>;

/**
 * Joins the screens with the core and with Android.
 *
 * `PhoneFlow` decides each screen, and `PhoneScreens` draws it. This component
 * starts the work that the state names: one job of the core for each
 * `Working`, and one hand-over for each `Opening`. It has no rule of its own
 * for the content of a file.
 */
@:genes.reactComponent
function PhoneApp():Element {
  final state = useState(PhoneFlow.initial());
  final model:AppModel = state.value;
  // The handler of the back gesture lives longer than one drawing, so it reads the state here.
  final latest = useRef(model);
  latest.current = model;
  final work = useRef((null : Null<PhoneWork>));
  // A second link can arrive before React renders Receiving. Only one
  // picker or incoming copy may publish its result to the screen at a time.
  final selecting = useRef(false);
  final scheme = NativeHooks.useColorScheme();
  final window = NativeHooks.useWindowDimensions();
  final insets = NativeHooks.useSafeAreaInsets();

  function tell(event:AppEvent):Void
    state.update(current -> PhoneFlow.reduce(current, event));

  function listFiles():Void
    tell(switch AppBackups.shared.finishedFiles() {
      case Success(files): FilesListed([for (document in files) PhoneDevice.fileOf(document)]);
      case Failure(_): FilesUnavailable;
    });

  function selected(event:AppEvent):Void {
    selecting.current = false;
    tell(event);
  }

  function arrive(address:Null<String>):Void {
    if (address == null)
      return;
    final current = latest.current;
    if (!StringTools.startsWith(address, "content://") && !StringTools.startsWith(address, "file:")
      && address != "gamecarry://expo-sharing" && address != "gamecarry://expo-sharing/")
      return;
    if (selecting.current == true || (current != null && PhoneFlow.isWorking(current))) {
      // No copy now: it would use space for a file that the screen cannot take.
      if (StringTools.startsWith(address, "content://") || address.indexOf("://expo-sharing") > 0)
        tell(Noticed(ArrivedWhileBusy));
      return;
    }
    selecting.current = true;
    tell(Receiving);
    PhoneDevice.documents.arrival(address, PhoneDevice.MAXIMUM_BYTES).then(result -> selected(switch result {
      case Nothing: NothingArrived;
      case Arrived(document): Arrived(PhoneDevice.fileOf(document));
      case Refused(NotAFile): ArrivalFailed(NotAFile);
      case Refused(SeveralFiles): ArrivalFailed(SeveralFiles);
      case Refused(NotReadable): ArrivalFailed(NotReadable);
      case Refused(TooLarge(_)): ArrivalFailed(TooLarge);
    }));
  }

  function chooseFile():Void {
    selecting.current = true;
    PhoneDevice.documents.select({mimeTypes: ["*/*"], maximumBytes: PhoneDevice.MAXIMUM_BYTES}).then(result -> selected(switch result {
      case Selected(document): Arrived(PhoneDevice.fileOf(document));
      case Cancelled: Noticed(SelectionCancelled);
      case Invalid(SizeLimitExceeded(_)): ArrivalFailed(TooLarge);
      case Invalid(_) | NativeFailure(_): ArrivalFailed(NotReadable);
    }));
  }

  function start():Void->Void {
    PhoneDevice.documents.forgetArrivals();
    final stopped = PhoneDevice.note.takeNote();
    if (stopped != null)
      tell(Noticed(WorkWasStopped(stopped)));
    listFiles();
    Links.getInitialURL().then(arrive, (_rejection:Unknown) -> {});
    final links = Links.addEventListener(LinkEvent.Url, event -> arrive(event.url));
    final back = BackButton.addEventListener(BackEvent.Press, () -> {
      final current = latest.current;
      final used = current != null && PhoneFlow.backIsUsed(current);
      if (used)
        tell(Back);
      // `false` lets Android close the application from the first screen.
      used;
    });
    return () -> {
      links.remove();
      back.remove();
    };
  }

  function run(operation:Int, job:Job<LocalDocument, CheckedBackup>):Void {
    final current = new PhoneWork(progress -> tell(Progressed(operation, progress)));
    work.current = current;
    final taken = [for (file in model.files) file.name];
    final source:File = switch job {
      case CheckBackup(file) | MakeBackup(file): file;
      case MakeWorldFile(backup): backup.file;
    };
    PhoneDevice.note.noteWork(source.name);
    final result:PhoneResult<JobResult<LocalDocument, CheckedBackup>> = switch job {
      case CheckBackup(file):
        AppBackups.shared.checkBackup(file.document, current).map(outcome -> outcome.map(checked -> Checked(PhoneDevice.backupOf(checked, file))));
      case MakeWorldFile(backup):
        AppBackups.shared.makeWorldFile(backup.checked, PhoneFlow.freeName(backup.file.name, PhoneFlow.WORLD_FILE_EXTENSION, taken), current)
          .map(outcome -> outcome.map(made -> WorldFileMade(PhoneDevice.fileOf(made.document))));
      case MakeBackup(worldFile):
        // Android reads the installed package on a worker thread. A stop during that read prevents the backup.
        final made:PhoneResult<CheckedBackup> = AppBackups.program().flatMap(identity -> switch identity {
          case Failure(problem): Future.sync(Failure(problem));
          case Success(_) if (current.isCancelled()): Future.sync(Failure(PhoneProblem.Cancelled));
          case Success(program):
            AppBackups.shared.makeBackup(worldFile.document, PhoneFlow.freeName(worldFile.name, PhoneFlow.BACKUP_EXTENSION, taken), program, current);
        });
        made.map(outcome -> outcome.map(checked -> BackupMade(PhoneDevice.backupOf(checked, PhoneDevice.fileOf(checked.document)))));
    };
    result.handle(outcome -> {
      PhoneDevice.note.clearWork();
      listFiles();
      tell(Finished(operation, switch outcome {
        case Success(value): value;
        case Failure(problem): Failed(problem);
      }));
    });
  }

  /** Starts the work of the newest operation. React calls it one time for each operation number. */
  function startOperation():Void
    switch model.screen {
      case Working(operation, job, _, _) if (operation == model.operations): run(operation, job);
      case WorldFileReady(worldFile, Opening(operation)) if (operation == model.operations):
        PhoneDevice.documents.handOver(worldFile.document, PhoneDevice.WORLD_FILE_TYPE).then(result -> tell(HandOverEnded(operation, result == HandedOver)));
      case _:
    }

  function grant(wish:Wish<LocalDocument, CheckedBackup>):Void {
    if (selecting.current == true)
      return;
    switch wish {
      case Tell(event): tell(event);
      case ChooseFile:
        tell(NoticeRead);
        chooseFile();
      case Stop:
        final current = work.current;
        if (current != null)
          current.cancel();
        tell(StopRequested);
      case Share(file):
        tell(NoticeRead);
        PhoneDevice.documents.share(file.document).then(result -> switch result {
          case Shared:
          case SharingUnavailable | NativeFailure(_): tell(Noticed(ShareFailed));
        });
      case SaveCopy(file):
        tell(NoticeRead);
        PhoneDevice.documents.saveCopy(file.document).then(result -> tell(Noticed(switch result {
          case Saved: Saved(file.name);
          case NoFolderSelected: NothingSaved;
          case NativeFailure(_): SaveFailed;
        })));
      case Delete(file):
        tell(DeleteEnded(file.name, AppBackups.shared.deleteFile(file.name).match(Success(true))));
    }
  }

  useEffect(start, deps());
  useEffect(startOperation, deps(model.operations));

  return PhoneScreens.render({
    model: model,
    frame: {dark: scheme == "dark", width: window.width, insets: insets},
    wish: grant
  });
}

/** The parts of the phone that the application uses. One of each exists. */
private class PhoneDevice {
  /** Expo copies before reporting size. Refuse files of 4 GiB or more before verification. */
  public static inline final MAXIMUM_BYTES = 4294967295.0;

  /** Android has no type for a `.mcworld` file. Minecraft finds the file by the end of its name. */
  public static inline final WORLD_FILE_TYPE = "application/octet-stream";

  public static final documents = official(AppBackups.openWorld);
  public static final note = new WorkNote(new AppStorage(new OfficialAppStorageHost()));

  public static function fileOf(document:LocalDocument):File
    return {document: document, name: document.name, sizeBytes: document.sizeBytes};

  public static function backupOf(checked:CheckedBackup, file:File):Backup {
    final manifest = checked.manifest;
    final worldBytes = Std.parseFloat(manifest.integrity.totalPayloadBytes);
    final worldFiles = Std.parseInt(manifest.integrity.payloadEntryCount);
    return {
      checked: checked,
      file: file,
      createdAt: manifest.createdAt,
      worldBytes: worldBytes,
      worldFiles: worldFiles == null ? 0 : worldFiles,
      fromWorldFile: Lambda.exists(manifest.artifacts, artifact -> artifact.source.logicalRootId == "mcworld-file")
    };
  }
}
