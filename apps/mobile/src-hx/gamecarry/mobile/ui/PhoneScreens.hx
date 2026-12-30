package gamecarry.mobile.ui;

import gamecarry.mobile.flow.PhoneFlow;
import gamecarry.mobile.flow.PhoneFlow.BackupFacts;
import gamecarry.mobile.flow.PhoneFlow.Event;
import gamecarry.mobile.flow.PhoneFlow.FileFacts;
import gamecarry.mobile.flow.PhoneFlow.FileKind;
import gamecarry.mobile.flow.PhoneFlow.HandOver;
import gamecarry.mobile.flow.PhoneFlow.Job;
import gamecarry.mobile.flow.PhoneFlow.Model;
import gamecarry.mobile.flow.PhoneFlow.Notice;
import gamecarry.mobile.flow.PhoneFlow.Trouble;
import gamecarry.mobile.flow.PhoneTexts;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProgress;
import gamecarry.mobile.native.Native.Box;
import gamecarry.mobile.native.Native.BoxLook;
import gamecarry.mobile.native.Native.Direction;
import gamecarry.mobile.native.Native.Label;
import gamecarry.mobile.native.Native.Role;
import gamecarry.mobile.native.Native.Scroll;
import gamecarry.mobile.native.Native.StatusBar;
import gamecarry.mobile.native.Native.StatusIcons;
import gamecarry.mobile.native.Native.TextLook;
import gamecarry.mobile.native.Native.Wrap;
import gamecarry.mobile.ui.Brand.BrandMark;
import gamecarry.mobile.ui.Look.Frame;
import gamecarry.mobile.ui.Parts.ActionButton;
import gamecarry.mobile.ui.Parts.Body;
import gamecarry.mobile.ui.Parts.ButtonKind;
import gamecarry.mobile.ui.Parts.Card;
import gamecarry.mobile.ui.Parts.Chip;
import gamecarry.mobile.ui.Parts.Heading;
import gamecarry.mobile.ui.Parts.Hint;
import gamecarry.mobile.ui.Parts.Message;
import gamecarry.mobile.ui.Parts.Progress;
import gamecarry.mobile.ui.Parts.Title;
import gamecarry.mobile.ui.Parts.Tone;
import genes.react.Element;
import genes.react.JSX.*;
import reactnativehx.Style.FlexAlignment;
import reactnativehx.Style.FlexJustification;
import reactnativehx.Style.FontWeight;
import uihx.core.Theme.Palette;

/** What a person asks for with a touch. The application does the work. */
enum Wish<D, C> {
  /** A change of the screen only. */
  Tell(event:Event<D, C>);

  ChooseFile;
  Share(file:FileFacts<D>);
  SaveCopy(file:FileFacts<D>);
  Stop;
  Delete(file:FileFacts<D>);
}

typedef ScreenProps<D, C> = {
  final model:Model<D, C>;
  final frame:Frame;
  final wish:Wish<D, C>->Void;
}

/**
 * Draws one state of `PhoneFlow` with React Native parts.
 *
 * Why: each screen has one main action and plain words. The same function
 * draws a phone, a tablet, light and dark, so they cannot differ in content.
 *
 * What: `render` reads the state and nothing else. It starts no work and keeps
 * no state, so a test can draw each state without a phone.
 *
 * How: the content is one column in a scroll view, so large text and a turned
 * phone never hide a button. The column is not wider than `Look.COLUMN`. The
 * padding keeps the content out of the system bars.
 */
class PhoneScreens {
  public static function render<D, C>(props:ScreenProps<D, C>):Element {
    final model = props.model;
    final frame = props.frame;
    final palette = Look.palette(frame.dark);
    final wish = props.wish;
    final home = model.screen.match(Home);
    // Keep the viewport between the system bars even when the column scrolls.
    final root:BoxLook = {
      backgroundColor: palette.background,
      flex: 1.0,
      paddingTop: frame.insets.top,
      paddingBottom: frame.insets.bottom
    };
    final page:BoxLook = {
      alignItems: FlexAlignment.Center,
      flexGrow: 1.0,
      paddingTop: Look.SPACE_3,
      paddingBottom: Look.SPACE_6,
      paddingLeft: frame.insets.left + Look.SPACE_4,
      paddingRight: frame.insets.right + Look.SPACE_4
    };
    final column:BoxLook = {
      alignSelf: FlexAlignment.Center,
      gap: Look.SPACE_4,
      maxWidth: home && Look.isWide(frame) ? Look.COLUMN * 1.5 : Look.COLUMN,
      width: Math.min(frame.width - frame.insets.left - frame.insets.right - Look.SPACE_4 * 2,
        home && Look.isWide(frame) ? Look.COLUMN * 1.5 : Look.COLUMN)
    };
    final note = model.notice;
    // A new page or result starts at the top. Progress and file refreshes keep the scroll position.
    final pageId = screenId(model);
    final scrollKey = note == null ? pageId : pageId + "/" + PhoneTexts.notice(note);
    return <Box style={root} testID={pageId}>
      <StatusBar barStyle={frame.dark ? StatusIcons.Light : StatusIcons.Dark} />
      <Scroll key={scrollKey} contentContainerStyle={page} testID="screen-scroll">
        <Box style={column}>
          {topBar(model, palette, wish)}
          {model.receiving ? <Message palette={palette} testID="receiving" text={PhoneTexts.RECEIVING} tone={Plain} /> : null}
          {note == null ? null : <Message palette={palette} testID="notice" text={PhoneTexts.notice(note)} tone={noticeTone(note)} />}
          {content(model, frame, palette, wish)}
        </Box>
      </Scroll>
    </Box>;
  }

  /** The name of the state, for a test that looks for a screen. */
  public static function screenId<D, C>(model:Model<D, C>):String
    return switch model.screen {
      case Home: model.deleteQuestion == null ? "screen-home" : "screen-delete-question";
      case AskKind(_): "screen-ask-kind";
      case Working(_, _, _, _): "screen-working";
      case BackupChecked(_): "screen-backup-checked";
      case BackupReady(_): "screen-backup-ready";
      case WorldFileReady(_, NotYet): "screen-world-file";
      case WorldFileReady(_, Opening(_)): "screen-opening";
      case WorldFileReady(_, HandedOver): "screen-handed-over";
      case WorldFileReady(_, NotTaken): "screen-not-taken";
      case Stuck(_): "screen-problem";
    };

  static function noticeTone(notice:Notice):Tone
    return switch notice {
      case Saved(_): Proof;
      case SaveFailed | ShareFailed | DeleteFailed: Failure;
      case ArrivedWhileBusy | WorkWasStopped(_): Pending;
      case SelectionCancelled | Stopped | NothingSaved | Deleted(_): Plain;
    };

  static function topBar<D, C>(model:Model<D, C>, palette:Palette, wish:Wish<D, C>->Void):Element {
    final bar:BoxLook = {alignItems: FlexAlignment.Center, flexDirection: Direction.Row, gap: Look.SPACE_3, minHeight: 56.0};
    final name:TextLook = {color: palette.text, fontSize: 20.0, fontWeight: FontWeight.Bold, flexShrink: 1.0};
    // Work has a stop button, and a back button there would look like a second one.
    final canGoBack = PhoneFlow.backIsUsed(model) && !PhoneFlow.isWorking(model) && model.deleteQuestion == null;
    return <Box style={bar}>
      {canGoBack
        ? <ActionButton kind={Quiet} label="←" spokenLabel={PhoneTexts.BACK} onPress={() -> wish(Tell(Back))} palette={palette} testID="back" />
        : <BrandMark dark={palette == Look.palette(true)} size={40.0} />}
      <Label style={name}>{PhoneTexts.APP_NAME}</Label>
    </Box>;
  }

  static function content<D, C>(model:Model<D, C>, frame:Frame, palette:Palette, wish:Wish<D, C>->Void):Element {
    final question = model.deleteQuestion;
    return switch model.screen {
      case Home: question == null ? home(model, frame, palette, wish) : deleteQuestion(question, palette, wish);
      case AskKind(file): askKind(file, palette, wish);
      case Working(_, job, progress, stopping): working(job, progress, stopping, palette, wish);
      case BackupChecked(backup): backupChecked(backup, palette, wish);
      case BackupReady(backup): backupReady(backup, palette, wish);
      case WorldFileReady(worldFile, handOver): worldFileScreen(worldFile, handOver, palette, wish);
      case Stuck(trouble): stuck(trouble, palette, wish);
    };
  }

  static function home<D, C>(model:Model<D, C>, frame:Frame, palette:Palette, wish:Wish<D, C>->Void):Element {
    final tasks:BoxLook = Look.isWide(frame)
      ? {flexDirection: Direction.Row, gap: Look.SPACE_4, alignItems: FlexAlignment.Stretch}
      : {flexDirection: Direction.Column, gap: Look.SPACE_4};
    final wide = Look.isWide(frame);
    return <Box style={{gap: Look.SPACE_5}}>
      <Title palette={palette} testID="home-title">{PhoneTexts.LEAD}</Title>
      <Box style={tasks}>
        <Card grows={wide} palette={palette} testID="task-from-pc">
          <Heading palette={palette}>{PhoneTexts.FROM_PC_TITLE}</Heading>
          <Body palette={palette}>{PhoneTexts.FROM_PC_BODY}</Body>
          <ActionButton kind={Primary} label={PhoneTexts.FROM_PC_ACTION} onPress={() -> wish(ChooseFile)} palette={palette} testID="choose-backup" />
        </Card>
        <Card grows={wide} palette={palette} testID="task-keep-safe">
          <Heading palette={palette}>{PhoneTexts.KEEP_SAFE_TITLE}</Heading>
          <Body palette={palette}>{PhoneTexts.KEEP_SAFE_BODY}</Body>
          <ActionButton kind={Outline} label={PhoneTexts.KEEP_SAFE_ACTION} onPress={() -> wish(ChooseFile)} palette={palette} testID="choose-world-file" />
          <Hint palette={palette} testID="export-limit">{PhoneTexts.KEEP_SAFE_LIMIT}</Hint>
        </Card>
      </Box>
      <Box style={{gap: Look.SPACE_3}} testID="stored-files">
        <Heading palette={palette}>{PhoneTexts.FILES_TITLE}</Heading>
        {model.filesUnavailable
          ? <Message palette={palette} testID="stored-files-unavailable" text={PhoneTexts.FILES_UNAVAILABLE} tone={Failure} />
          : model.files.length == 0
          ? <Hint palette={palette} testID="stored-files-empty">{PhoneTexts.FILES_EMPTY}</Hint>
          : <Box style={{gap: Look.SPACE_2}}>{[for (index => file in model.files) storedFile(index, file, palette, wish)]}</Box>}
      </Box>
    </Box>;
  }

  static function storedFile<D, C>(index:Int, file:FileFacts<D>, palette:Palette, wish:Wish<D, C>->Void):Element {
    final row:BoxLook = {
      alignItems: FlexAlignment.Center,
      backgroundColor: palette.surface,
      borderColor: palette.border,
      borderRadius: Look.RADIUS_MEDIUM,
      borderWidth: 1.0,
      flexDirection: Direction.Row,
      flexWrap: Wrap.Wrap,
      gap: Look.SPACE_2,
      justifyContent: FlexJustification.SpaceBetween,
      padding: Look.SPACE_3
    };
    final facts:BoxLook = {flexGrow: 1.0, flexShrink: 1.0, gap: Look.SPACE_1, minWidth: 160.0};
    final name:TextLook = {color: palette.text, fontSize: 16.0, lineHeight: 22.0, fontWeight: FontWeight.SemiBold};
    final buttons:BoxLook = {flexDirection: Direction.Row, flexWrap: Wrap.Wrap, gap: Look.SPACE_2};
    return <Box key={file.name} style={row} testID={'stored-file-$index'}>
      <Box style={facts}>
        <Label style={name}>{file.name}</Label>
        <Hint palette={palette}>{PhoneTexts.storedKind(file.name)} · {PhoneTexts.size(file.sizeBytes)}</Hint>
      </Box>
      <Box style={buttons}>
        <ActionButton kind={Outline} label="Open" spokenLabel={PhoneTexts.openLabel(file.name)} onPress={() -> wish(Tell(OpenStored(file)))} palette={palette}
          testID={'open-stored-$index'} />
        <ActionButton kind={Quiet} label={PhoneTexts.DELETE_YES} spokenLabel={PhoneTexts.deleteLabel(file.name)} onPress={() -> wish(Tell(DeleteAsked(file)))}
          palette={palette} testID={'delete-stored-$index'} />
      </Box>
    </Box>;
  }

  static function deleteQuestion<D, C>(file:FileFacts<D>, palette:Palette, wish:Wish<D, C>->Void):Element
    return <Card palette={palette} testID="delete-question">
      <Title palette={palette}>{PhoneTexts.deleteTitle(file.name)}</Title>
      <Body palette={palette}>{PhoneTexts.DELETE_BODY}</Body>
      <ActionButton kind={Danger} label={PhoneTexts.DELETE_YES} onPress={() -> wish(Delete(file))} palette={palette} testID="delete-yes" />
      <ActionButton kind={Outline} label={PhoneTexts.DELETE_NO} onPress={() -> wish(Tell(DeleteRefused))} palette={palette} testID="delete-no" />
    </Card>;

  static function askKind<D, C>(file:FileFacts<D>, palette:Palette, wish:Wish<D, C>->Void):Element
    return <Card palette={palette}>
      <Title palette={palette}>{PhoneTexts.ASK_KIND_TITLE}</Title>
      <Body palette={palette}>{PhoneTexts.askKindBody(file.name)}</Body>
      <Hint palette={palette}>{PhoneTexts.size(file.sizeBytes)}</Hint>
      <ActionButton kind={Outline} label={PhoneTexts.ASK_KIND_BACKUP} onPress={() -> wish(Tell(KindChosen(FileKind.Backup)))} palette={palette}
        testID="kind-backup" />
      <ActionButton kind={Outline} label={PhoneTexts.ASK_KIND_WORLD} onPress={() -> wish(Tell(KindChosen(FileKind.WorldFile)))} palette={palette}
        testID="kind-world-file" />
      <ActionButton kind={Quiet} label={PhoneTexts.CANCEL} onPress={() -> wish(Tell(Back))} palette={palette} testID="kind-cancel" />
    </Card>;

  static function working<D, C>(job:Job<D, C>, progress:Null<PhoneProgress>, stopping:Bool, palette:Palette, wish:Wish<D, C>->Void):Element {
    final file = switch job {
      case CheckBackup(file) | MakeBackup(file): file;
      case MakeWorldFile(backup): backup.file;
    };
    final step = PhoneTexts.step(progress == null ? null : progress.step);
    return <Card palette={palette}>
      <Title palette={palette} testID="working-title">{PhoneTexts.jobTitle(job)}</Title>
      <Body palette={palette}>{PhoneTexts.fileName(file.name)}</Body>
      <Progress label={step} palette={palette} percent={progress == null ? 0 : PhoneTexts.percent(progress.fraction)} />
      <Body palette={palette} testID="working-step">{stopping ? PhoneTexts.STOPPING : step}</Body>
      <Hint palette={palette}>{PhoneTexts.KEEP_OPEN}</Hint>
      <ActionButton disabled={stopping} kind={Outline} label={stopping ? PhoneTexts.STOPPING : PhoneTexts.STOP} onPress={() -> wish(Stop)} palette={palette}
        testID="stop" />
    </Card>;
  }

  static function backupFacts<D, C>(backup:BackupFacts<D, C>, palette:Palette):Element
    return <Box style={{gap: Look.SPACE_1}} testID="backup-facts">
      <Body palette={palette}>{PhoneTexts.WORLD_KIND}</Body>
      <Body palette={palette}>{PhoneTexts.worldSize(backup.worldBytes, backup.worldFiles)}</Body>
      <Body palette={palette}>{PhoneTexts.madeAt(backup.createdAt)}</Body>
      {backup.fromWorldFile ? <Hint palette={palette}>{PhoneTexts.FROM_WORLD_FILE}</Hint> : null}
    </Box>;

  static function backupChecked<D, C>(backup:BackupFacts<D, C>, palette:Palette, wish:Wish<D, C>->Void):Element
    return <Box style={{gap: Look.SPACE_4}}>
      <Card palette={palette}>
        <Chip label={PhoneTexts.CHECKED} palette={palette} testID="checked-chip" tone={Proof} />
        <Title palette={palette} testID="backup-name">{PhoneTexts.fileName(backup.file.name)}</Title>
        {backupFacts(backup, palette)}
        <Hint palette={palette}>{PhoneTexts.BACKUP_CHECKED}</Hint>
      </Card>
      <ActionButton kind={Primary} label={PhoneTexts.OPEN_IN_MINECRAFT} onPress={() -> wish(Tell(OpenInMinecraft))} palette={palette} testID="open-in-minecraft" />
      <Hint palette={palette}>{PhoneTexts.OPEN_IN_MINECRAFT_HINT}</Hint>
      {fileActions(backup.file, PhoneTexts.SHARE_BACKUP, palette, wish)}
    </Box>;

  static function backupReady<D, C>(backup:BackupFacts<D, C>, palette:Palette, wish:Wish<D, C>->Void):Element
    return <Box style={{gap: Look.SPACE_4}}>
      <Card palette={palette}>
        <Chip label={PhoneTexts.CHECKED} palette={palette} testID="checked-chip" tone={Proof} />
        <Title palette={palette}>{PhoneTexts.BACKUP_READY_TITLE}</Title>
        <Body palette={palette} testID="backup-name">{PhoneTexts.fileName(backup.file.name)}</Body>
        {backupFacts(backup, palette)}
        <Hint palette={palette}>{PhoneTexts.BACKUP_READY}</Hint>
      </Card>
      <Card palette={palette} tone={Pending}>
        <Chip label={PhoneTexts.ONLY_ON_PHONE_LABEL} palette={palette} testID="only-on-phone" tone={Pending} />
        <Body palette={palette}>{PhoneTexts.ONLY_ON_PHONE}</Body>
      </Card>
      <ActionButton kind={Primary} label={PhoneTexts.SAVE_COPY} onPress={() -> wish(SaveCopy(backup.file))} palette={palette} testID="save-copy" />
      <ActionButton kind={Outline} label={PhoneTexts.SHARE_BACKUP} onPress={() -> wish(Share(backup.file))} palette={palette} testID="share-file" />
      <ActionButton kind={Quiet} label={PhoneTexts.DONE} onPress={() -> wish(Tell(Back))} palette={palette} testID="done" />
      <Hint palette={palette}>{PhoneTexts.KEEP_SAFE_LIMIT}</Hint>
    </Box>;

  static function fileActions<D, C>(file:FileFacts<D>, shareLabel:String, palette:Palette, wish:Wish<D, C>->Void):Element
    return <Box style={{gap: Look.SPACE_3}}>
      <ActionButton kind={Outline} label={shareLabel} onPress={() -> wish(Share(file))} palette={palette} testID="share-file" />
      <ActionButton kind={Outline} label={PhoneTexts.SAVE_COPY} onPress={() -> wish(SaveCopy(file))} palette={palette} testID="save-copy" />
    </Box>;

  static function worldFileScreen<D, C>(file:FileFacts<D>, handOver:HandOver, palette:Palette, wish:Wish<D, C>->Void):Element {
    final open = () -> wish(Tell(OpenInMinecraft));
    final facts = <Hint palette={palette} testID="world-file-name">{PhoneTexts.fileName(file.name)} · {PhoneTexts.size(file.sizeBytes)}</Hint>;
    return switch handOver {
      case NotYet:
        <Box style={{gap: Look.SPACE_4}}>
          <Card palette={palette}>
            <Title palette={palette}>{PhoneTexts.fileName(file.name)}</Title>
            <Body palette={palette}>{PhoneTexts.WORLD_FILE_MADE}</Body>
            <Hint palette={palette}>{PhoneTexts.size(file.sizeBytes)}</Hint>
          </Card>
          <ActionButton kind={Primary} label={PhoneTexts.OPEN_IN_MINECRAFT} onPress={open} palette={palette} testID="open-in-minecraft" />
          {fileActions(file, PhoneTexts.SHARE_WORLD_FILE, palette, wish)}
        </Box>;
      case Opening(_):
        <Card palette={palette}>
          <Title palette={palette}>{PhoneTexts.OPENING_TITLE}</Title>
          <Body palette={palette}>{PhoneTexts.OPENING_BODY}</Body>
          {facts}
        </Card>;
      case HandedOver:
        <Box style={{gap: Look.SPACE_4}}>
          <Card palette={palette} tone={Pending}>
            <Chip label={PhoneTexts.HANDED_OVER_LABEL} palette={palette} testID="handed-over-chip" tone={Pending} />
            <Title palette={palette}>{PhoneTexts.HANDED_OVER_TITLE}</Title>
            <Body palette={palette} testID="handed-over-body">{PhoneTexts.HANDED_OVER_BODY}</Body>
            {facts}
          </Card>
          <ActionButton kind={Primary} label={PhoneTexts.DONE} onPress={() -> wish(Tell(Back))} palette={palette} testID="done" />
          <Hint palette={palette}>{PhoneTexts.HANDED_OVER_HELP}</Hint>
          <ActionButton kind={Outline} label={PhoneTexts.TRY_AGAIN} onPress={open} palette={palette} testID="open-in-minecraft" />
          {fileActions(file, PhoneTexts.SHARE_WORLD_FILE, palette, wish)}
        </Box>;
      case NotTaken:
        <Box style={{gap: Look.SPACE_4}}>
          <Card palette={palette} tone={Failure}>
            <Chip label={PhoneTexts.NOT_TAKEN_LABEL} palette={palette} testID="not-taken-chip" tone={Failure} />
            <Title palette={palette}>{PhoneTexts.NOT_TAKEN_TITLE}</Title>
            <Body palette={palette}>{PhoneTexts.NOT_TAKEN_BODY}</Body>
            {facts}
          </Card>
          <ActionButton kind={Primary} label={PhoneTexts.SHARE_WORLD_FILE} onPress={() -> wish(Share(file))} palette={palette} testID="share-file" />
          <ActionButton kind={Outline} label={PhoneTexts.SAVE_COPY} onPress={() -> wish(SaveCopy(file))} palette={palette} testID="save-copy" />
          <ActionButton kind={Quiet} label={PhoneTexts.TRY_AGAIN} onPress={open} palette={palette} testID="open-in-minecraft" />
        </Box>;
    };
  }

  static function stuck<D, C>(trouble:Trouble<D, C>, palette:Palette, wish:Wish<D, C>->Void):Element {
    final text = PhoneTexts.trouble(trouble);
    final files = PhoneTexts.troubleFiles(trouble);
    final canRetry = text.canTryAgain && trouble.match(Work(_, _));
    return <Box style={{gap: Look.SPACE_4}}>
      <Card palette={palette} tone={Failure}>
        <Box accessibilityRole={Role.Alert}>
          <Title palette={palette} testID="problem-title">{text.title}</Title>
        </Box>
        <Body palette={palette} testID="problem-happened">{text.happened}</Body>
        {files.shown.length == 0 ? null : <Box style={{gap: Look.SPACE_1}} testID="problem-files">
          {[for (path in files.shown) <Hint key={path} palette={palette}>{path}</Hint>]}
          {files.more == 0 ? null : <Hint palette={palette}>{PhoneTexts.moreFiles(files.more)}</Hint>}
        </Box>}
      </Card>
      <Card palette={palette}>
        <Heading palette={palette}>What you can do</Heading>
        <Body palette={palette} testID="problem-next">{text.next}</Body>
      </Card>
      {canRetry ? <ActionButton kind={Primary} label={PhoneTexts.TRY_AGAIN} onPress={() -> wish(Tell(TryAgain))} palette={palette} testID="try-again" /> : null}
      {trouble.match(Arrival(_))
        ? <ActionButton kind={Primary} label={PhoneTexts.CHOOSE_FILE} onPress={() -> wish(ChooseFile)} palette={palette} testID="choose-backup" />
        : null}
      <ActionButton kind={Outline} label={PhoneTexts.BACK} onPress={() -> wish(Tell(Back))} palette={palette} testID="problem-back" />
    </Box>;
  }
}
