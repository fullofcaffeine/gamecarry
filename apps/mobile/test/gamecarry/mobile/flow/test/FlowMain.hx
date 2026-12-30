package gamecarry.mobile.flow.test;

import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BedrockWorldBackupProblem;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BedrockWorldBackupProblemKind;
import gamecarry.minecraft.bedrock.BedrockWorldFilePlanner.BedrockWorldFileProblem;
import gamecarry.minecraft.bedrock.BedrockWorldFilePlanner.BedrockWorldFileProblemKind;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProblem;
import gamecarry.mobile.core.WorldFileRules.WorldFileProblem;
import gamecarry.mobile.flow.PhoneFlow;
import gamecarry.mobile.flow.PhoneFlow.ArrivalProblem;
import gamecarry.mobile.flow.PhoneFlow.BackupFacts;
import gamecarry.mobile.flow.PhoneFlow.Event;
import gamecarry.mobile.flow.PhoneFlow.FileFacts;
import gamecarry.mobile.flow.PhoneFlow.FileKind;
import gamecarry.mobile.flow.PhoneFlow.Model;
import gamecarry.mobile.flow.PhoneFlow.Notice;
import gamecarry.mobile.flow.PhoneFlow.Screen;
import gamecarry.mobile.flow.PhoneTexts;
import gamecarry.mobile.flow.PhoneTexts.ProblemText;

private typedef M = Model<String, String>;
private typedef E = Event<String, String>;

/**
 * Tests the rules of the screens and each text, without a screen.
 *
 * A file handle and the proof of a check are strings here. The rules never
 * read them, so the tests need no phone and no file.
 */
class FlowMain {
  static var checks = 0;

  static function main():Void {
    names();
    arrivals();
    backupToMinecraft();
    worldFileToBackup();
    lateAnswers();
    stopAndFailure();
    backGesture();
    storedFiles();
    busy();
    problemTexts();
    plainWords();
    smallTexts();
    trace('Verified the rules of the screens and each text ($checks checks).');
  }

  static function names():Void {
    same(PhoneFlow.kindOf("World.GPB"), FileKind.Backup, "A .gpb name is a backup.");
    same(PhoneFlow.kindOf("My world.McWorld"), FileKind.WorldFile, "A .mcworld name is a world file.");
    same(PhoneFlow.kindOf("world.zip"), FileKind.Unknown, "Another name says nothing.");
    same(PhoneFlow.kindOf(".gpb"), FileKind.Unknown, "Only an extension is no name.");
    same(PhoneFlow.kindOf(""), FileKind.Unknown, "No name says nothing.");
    same(PhoneFlow.kindOf("world.gpb.exe"), FileKind.Unknown, "Only the end of the name counts.");

    same(PhoneFlow.freeName("My world.gpb", ".mcworld", []), "My world.mcworld", "The new file gets the name of the source.");
    same(PhoneFlow.freeName("My world.gpb", ".mcworld", ["my WORLD.mcworld"]), "My world (2).mcworld", "A taken name gets a number, without regard to letter case.");
    same(PhoneFlow.freeName("a.mcworld", ".gpb", ["a.gpb", "a (2).gpb"]), "a (3).gpb", "The number goes up until the name is free.");
    same(PhoneFlow.freeName("../../evil/..\\x:y.mcworld", ".gpb", []), "Minecraft world.gpb", "A name from another application cannot name a folder.");
    same(PhoneFlow.freeName("", ".gpb", []), "Minecraft world.gpb", "A file without a name gets a name.");
    same(PhoneFlow.freeName(" \t .mcworld", ".gpb", []), "Minecraft world.gpb", "Only spaces are no name.");
    for (invalid in ["NUL", StringTools.rpad("", "界", 80), StringTools.rpad("", "a", 79) + "🧱"])
      same(PhoneFlow.freeName(invalid + ".mcworld", ".gpb", ["Minecraft world.gpb"]), "Minecraft world (2).gpb",
        "A name the core cannot write gets a free, portable name.");
    final long = PhoneFlow.freeName(StringTools.rpad("", "w", 500) + ".mcworld", ".gpb", []);
    check(long.length <= 120, "A long name is cut.");
    check(StringTools.endsWith(long, ".gpb"), "A cut name keeps its end.");
  }

  static function arrivals():Void {
    var model = start();
    final cancelled = tell(model, Noticed(SelectionCancelled));
    check(cancelled.screen.match(Home) && cancelled.operations == 0 && !cancelled.receiving, "A closed picker started work.");
    same(PhoneTexts.notice(SelectionCancelled), "Selection cancelled. No backup was opened.", "Cancel must leave the backup unopened.");
    model = tell(model, Receiving);
    check(model.receiving, "The copy of a file shows a message.");
    model = tell(model, NothingArrived);
    check(!model.receiving && model.screen.match(Home), "No file changes nothing.");

    model = tell(tell(start(), Receiving), Arrived(file("world.gpb")));
    check(model.screen.match(Working(1, CheckBackup(_), null, false)), "A backup that arrives is checked at once.");
    check(!model.receiving, "The message of the copy goes away.");

    model = tell(start(), Arrived(file("world.mcworld")));
    check(model.screen.match(Working(1, MakeBackup(_), null, false)), "A world file that arrives becomes a backup.");

    model = tell(start(), Arrived(file("")));
    check(model.screen.match(AskKind(_)), "A file without a useful name needs a question.");
    same(tell(model, KindChosen(Unknown)), model, "The question needs an answer.");
    check(tell(model, KindChosen(Backup)).screen.match(Working(1, CheckBackup(_), _, _)), "The answer 'backup' starts the check.");
    check(tell(model, KindChosen(WorldFile)).screen.match(Working(1, MakeBackup(_), _, _)), "The answer 'world file' starts the backup.");
    check(tell(model, Back).screen.match(Home), "The question can be left.");
    same(tell(start(), KindChosen(Backup)), start(), "An answer without a question does nothing.");

    for (problem in [NotAFile, SeveralFiles, NotReadable, ArrivalProblem.TooLarge]) {
      model = tell(tell(start(), Receiving), ArrivalFailed(problem));
      check(model.screen.match(Stuck(Arrival(_))) && !model.receiving, 'A refused arrival is a problem screen: $problem');
      same(tell(model, TryAgain), model, "A refused arrival has no work to start again.");
      check(tell(model, Back).screen.match(Home), "The problem screen can be left.");
    }
  }

  static function backupToMinecraft():Void {
    var model = tell(start(), Arrived(file("world.gpb")));
    same(tell(model, OpenInMinecraft), model, "No world file before the check ends.");
    model = tell(model, Progressed(1, {step: Checking, fraction: 0.5}));
    check(model.screen.match(Working(1, _, {step: Checking, fraction: 0.5}, false)), "Progress is shown.");
    same(tell(model, Finished(1, WorldFileMade(file("x.mcworld")))), model, "An answer of the wrong kind is no proof of a check.");
    same(tell(model, Finished(1, BackupMade(backup("world.gpb")))), model, "A made backup is not the answer of a check.");

    model = tell(model, Finished(1, Checked(backup("world.gpb"))));
    check(model.screen.match(BackupChecked(_)), "A complete check shows the backup.");
    same(model.operations, 1, "A result starts no work.");

    model = tell(model, OpenInMinecraft);
    check(model.screen.match(Working(2, MakeWorldFile(_), null, false)), "'Open in Minecraft' makes the world file first.");
    model = tell(model, Finished(2, WorldFileMade(file("world.mcworld"))));
    check(model.screen.match(WorldFileReady(_, Opening(3))), "The finished world file is handed over at once.");
    same(tell(model, OpenInMinecraft), model, "One hand-over at a time.");

    final taken = tell(model, HandOverEnded(3, true));
    check(taken.screen.match(WorldFileReady(_, HandedOver)), "Android started an application: handed over.");
    final again = tell(taken, OpenInMinecraft);
    check(again.screen.match(WorldFileReady(_, Opening(4))), "The hand-over can be done again.");
    check(tell(again, HandOverEnded(4, false)).screen.match(WorldFileReady(_, NotTaken)), "No application: not handed over.");
    check(tell(tell(again, HandOverEnded(4, false)), OpenInMinecraft).screen.match(WorldFileReady(_, Opening(5))), "And again after that.");
    check(tell(taken, Back).screen.match(Home), "'Done' goes to the first screen.");
  }

  static function worldFileToBackup():Void {
    var model = tell(start(), Arrived(file("world.mcworld")));
    same(tell(model, Finished(1, Checked(backup("world.gpb")))), model, "A check is not the answer of this work.");
    model = tell(model, Finished(1, BackupMade(backup("world.gpb"))));
    check(model.screen.match(BackupReady(_)), "The new backup is shown.");
    same(tell(model, OpenInMinecraft), model, "The backup of a world from this phone is not sent back to Minecraft from this screen.");
    check(tell(model, Back).screen.match(Home), "The screen can be left.");
  }

  static function lateAnswers():Void {
    var model = tell(start(), Arrived(file("a.gpb")));
    model = tell(model, Finished(1, Failed(NotABackup)));
    model = tell(tell(model, Back), Arrived(file("b.gpb")));
    check(model.screen.match(Working(2, _, _, _)), "The second work has the number 2.");
    same(tell(model, Progressed(1, {step: Writing, fraction: 0.9})), model, "Old progress changes nothing.");
    same(tell(model, Finished(1, Checked(backup("a.gpb")))), model, "An old result changes nothing.");
    same(tell(model, HandOverEnded(1, true)), model, "An old hand-over changes nothing.");
    same(tell(start(), Finished(1, Checked(backup("a.gpb")))), start(), "A result without work changes nothing.");

    var open = tell(tell(start(), OpenStored(file("w.mcworld"))), OpenInMinecraft);
    check(open.screen.match(WorldFileReady(_, Opening(1))), "A stored world file can be handed over.");
    same(tell(open, HandOverEnded(7, true)), open, "Another number is not this hand-over.");
    same(tell(open, Finished(1, WorldFileMade(file("x.mcworld")))), open, "A hand-over is not a job.");
  }

  static function stopAndFailure():Void {
    var model = tell(start(), Arrived(file("a.gpb")));
    model = tell(model, StopRequested);
    check(model.screen.match(Working(1, _, _, true)), "Stop is shown until the work ends.");
    same(tell(model, StopRequested), model, "Stop is asked one time.");
    check(tell(model, Progressed(1, {step: Checking, fraction: 0.2})).screen.match(Working(1, _, _, true)), "Progress keeps the stop.");
    final stopped = tell(model, Finished(1, Failed(Cancelled)));
    check(stopped.screen.match(Home), "A stopped check goes to the first screen.");
    same(stopped.notice, Notice.Stopped, "And says that it stopped.");
    // The work can end before it sees the stop. Then the person gets the result.
    check(tell(model, Finished(1, Checked(backup("a.gpb")))).screen.match(BackupChecked(_)), "A result that is faster than the stop is shown.");

    var making = tell(tell(tell(start(), Arrived(file("a.gpb"))), Finished(1, Checked(backup("a.gpb")))), OpenInMinecraft);
    final back = tell(making, Finished(2, Failed(Cancelled)));
    check(back.screen.match(BackupChecked(_)), "A stopped world file goes back to the checked backup.");
    same(back.notice, Notice.Stopped, "And says that it stopped.");

    final failed = tell(making, Finished(2, Failed(NoSpace)));
    check(failed.screen.match(Stuck(Work(NoSpace, MakeWorldFile(_)))), "A failure is a problem screen with the work.");
    check(tell(failed, TryAgain).screen.match(Working(3, MakeWorldFile(_), null, false)), "'Try again' starts the same work with a new number.");
    check(tell(failed, Back).screen.match(BackupChecked(_)), "Back from a failed world file keeps the checked backup.");

    final damaged = tell(tell(start(), Arrived(file("a.gpb"))), Finished(1, Failed(BackupDamaged)));
    check(damaged.screen.match(Stuck(Work(BackupDamaged, CheckBackup(_)))), "A damaged backup is a problem screen.");
    same(tell(damaged, OpenInMinecraft), damaged, "A damaged backup never goes to Minecraft.");
    check(tell(damaged, Back).screen.match(Home), "Back from a failed check goes to the first screen.");
  }

  static function backGesture():Void {
    check(!PhoneFlow.backIsUsed(start()), "On the first screen, back closes the application.");
    final working = tell(start(), Arrived(file("a.gpb")));
    check(PhoneFlow.backIsUsed(working), "During work, back does not close the application.");
    same(tell(working, Back), working, "And back does not stop the work.");
    final opening = tell(tell(start(), OpenStored(file("w.mcworld"))), OpenInMinecraft);
    same(tell(opening, Back), opening, "Back does not end a hand-over.");
    final question = tell(start(), DeleteAsked(file("a.gpb")));
    check(PhoneFlow.backIsUsed(question), "Back answers the question.");
    final answered = tell(question, Back);
    check(answered.deleteQuestion == null && answered.screen.match(Home), "Back means 'keep'.");
  }

  static function storedFiles():Void {
    final a = file("a.gpb");
    final w = file("w.mcworld");
    var model = tell(start(), FilesListed([a, w]));
    same(model.files.length, 2, "The list shows the files.");
    final unreadable = tell(model, FilesUnavailable);
    check(unreadable.filesUnavailable && unreadable.files.length == 0, "An unreadable list is not an empty shelf or a stale file handle.");
    check(!tell(unreadable, FilesListed([])).filesUnavailable, "An empty list is a successful read.");
    check(tell(model, OpenStored(a)).screen.match(Working(1, CheckBackup(_), _, _)), "A stored backup is checked again before use.");
    check(tell(model, OpenStored(w)).screen.match(WorldFileReady(_, NotYet)), "A stored world file is shown.");
    same(tell(model, OpenStored(file("notes.txt"))), model, "Another file cannot be opened.");

    final asked = tell(model, DeleteAsked(a));
    same(asked.deleteQuestion, a, "Delete asks first.");
    same(asked.files.length, 2, "The question deletes nothing.");
    final kept = tell(asked, DeleteRefused);
    check(kept.deleteQuestion == null && kept.files.length == 2, "'Keep' keeps the file.");
    final deleted = tell(asked, DeleteEnded("a.gpb", true));
    check(deleted.deleteQuestion == null && deleted.files.length == 1 && deleted.files[0] == w, "A deleted file leaves the list.");
    check(deleted.notice.match(Deleted("a.gpb")), "And the screen says so.");
    final failed = tell(asked, DeleteEnded("a.gpb", false));
    check(failed.files.length == 2 && failed.notice == DeleteFailed, "A failed delete keeps the file in the list and says so.");

    final working = tell(model, OpenStored(a));
    same(tell(working, DeleteAsked(w)), working, "No delete question during work.");
    check(tell(working, FilesListed([a])).screen.match(Working(1, _, _, _)), "A new list does not change the screen.");
    check(tell(deleted, NoticeRead).notice == null, "A message can be closed.");
    check(tell(tell(deleted, Arrived(file("b.gpb"))), Finished(1, Checked(backup("b.gpb")))).notice == null, "A new screen starts without the old message.");
  }

  static function busy():Void {
    final working = tell(start(), Arrived(file("a.gpb")));
    same(tell(working, Receiving), working, "No copy starts during work.");
    final second = tell(working, Arrived(file("b.gpb")));
    check(second.screen.match(Working(1, CheckBackup({name: "a.gpb"}), _, _)), "A file that arrives during work does not replace the work.");
    same(second.notice, ArrivedWhileBusy, "And the screen says that it was not taken.");
    same(second.operations, 1, "And no work starts for it.");
    final refused = tell(working, ArrivalFailed(SeveralFiles));
    check(refused.screen.match(Working(1, _, _, _)) && refused.notice == ArrivedWhileBusy, "A refused arrival during work does not hide the work.");
    final opening = tell(tell(start(), OpenStored(file("w.mcworld"))), OpenInMinecraft);
    check(tell(opening, Arrived(file("b.gpb"))).screen.match(WorldFileReady(_, Opening(1))), "A file that arrives during a hand-over does not replace it.");
    same(tell(working, OpenStored(file("c.gpb"))), working, "A stored file cannot be opened during work.");
    same(tell(working, TryAgain), working, "'Try again' needs a problem.");
  }

  /** Each problem that the core can give. A new problem in the core must get a line here. */
  static function problems():Array<PhoneProblem> {
    final list:Array<PhoneProblem> = [
      Busy, Cancelled, NameNotAllowed, NameTaken, NoSpace, StorageFailed, FileChanged, PhoneProblem.TooLarge, NotABackup, BackupDamaged, NewFileWrong,
      ClockWrong, ReceiptNotSaved, WorldLocked("world.lock")
    ];
    for (kind in BedrockWorldFileProblemKind.createAll())
      list.push(WorldNotPossible(new BedrockWorldFileProblem(kind, "code", "MESSAGE-OF-THE-PLANNER", ["db/secret-path"])));
    final refusals:Array<WorldFileProblem> = [
      WorldFileProblem.NotReadable, Encrypted("a"), NotAFile("a"), UnknownCompression("a"), UnsafeName, RepeatedName("a"), PathTooLong, ContentTooLarge,
      WorldInFolder("folder"), NotAWorld(["level.dat"])
    ];
    for (refusal in refusals)
      list.push(WorldFileRefused(refusal));
    for (kind in [RequestInvalid, ObservationInvalid, BedrockWorldBackupProblemKind.WorldIncomplete, BedrockWorldBackupProblemKind.ContentNotAllowed, ContentUnknown, PathCollision])
      list.push(WorldRefused(new BedrockWorldBackupProblem(kind, [{path: "a", reason: null}])));
    return list;
  }

  static function problemTexts():Void {
    final list = problems();
    final constructors = [for (problem in list) Type.enumConstructor(problem) => true];
    same([for (_ in constructors.keys()) 1].length, Type.getEnumConstructs(PhoneProblem).length, "The test has each problem of the core.");
    final refusals = new Map<String, Bool>();
    for (problem in list)
      switch problem {
        case WorldFileRefused(reason): refusals[Type.enumConstructor(reason)] = true;
        case _:
      }
    same([for (_ in refusals.keys()) 1].length, Type.getEnumConstructs(WorldFileProblem).length, "The test has each refusal of a world file.");

    final tryAgain:Array<String> = [];
    for (problem in list) {
      final text = PhoneTexts.problem(problem);
      complete(text, Std.string(problem));
      check(text.happened.indexOf("MESSAGE-OF-THE-PLANNER") < 0, "The text of a planner is not for this person.");
      if (text.canTryAgain)
        tryAgain.push(Type.enumConstructor(problem));
    }
    // The same file gives the same refusal again, so "Try again" would be a dead button there.
    same(tryAgain.join(","), "Busy,NameTaken,NoSpace,StorageFailed,NewFileWrong,ClockWrong,ReceiptNotSaved", "Only a problem of the phone offers 'Try again'.");

    for (problem in [NotAFile, SeveralFiles, NotReadable, ArrivalProblem.TooLarge]) {
      final text = PhoneTexts.arrival(problem);
      complete(text, Std.string(problem));
      check(!text.canTryAgain, "An arrival has no work to start again.");
    }
    same(Type.getEnumConstructs(ArrivalProblem).length, 4, "The test has each arrival problem.");

    final many = WorldRefused(new BedrockWorldBackupProblem(ContentUnknown, [for (index in 0...8) {path: 'file-$index', reason: null}]));
    final files = PhoneTexts.troubleFiles(Work(many, CheckBackup(file("a.gpb"))));
    same(files.shown.length, 5, "At most five files are named.");
    same(files.more, 3, "The others are counted.");
    same(PhoneTexts.moreFiles(3), "and 3 more", "The count has a text.");
    same(PhoneTexts.troubleFiles(Arrival(NotAFile)).shown.length, 0, "An arrival names no file of a world.");
  }

  static function complete(text:ProblemText, name:String):Void {
    check(text.title.length >= 8 && text.title.length <= 60, 'The title of $name is short: ${text.title}');
    check(text.happened.length >= 20, '$name says what happened.');
    check(text.next.length >= 10, '$name says what the person can do.');
    check(text.title != text.happened && text.happened != text.next, '$name has three different texts.');
  }

  /** Words that the person does not know, and words that claim more than GameCarry knows. */
  static final FORBIDDEN = [
    "bundle", "projection", "digest", "verif", "manifest", "receipt", "payload", "artifact", "sha", "hash", "zip", "uri", "intent", "imported", "restored",
    "import", "restore", "synced", "utf", "symlink", "cache"
  ];

  static function plainWords():Void {
    final texts:Array<String> = [
      PhoneTexts.LEAD, PhoneTexts.FROM_PC_TITLE, PhoneTexts.FROM_PC_BODY, PhoneTexts.FROM_PC_ACTION, PhoneTexts.KEEP_SAFE_TITLE, PhoneTexts.KEEP_SAFE_BODY,
      PhoneTexts.KEEP_SAFE_ACTION, PhoneTexts.KEEP_SAFE_LIMIT, PhoneTexts.FILES_TITLE, PhoneTexts.FILES_EMPTY, PhoneTexts.RECEIVING, PhoneTexts.DELETE_BODY,
      PhoneTexts.DELETE_YES, PhoneTexts.DELETE_NO, PhoneTexts.ASK_KIND_TITLE, PhoneTexts.ASK_KIND_BACKUP, PhoneTexts.ASK_KIND_WORLD, PhoneTexts.KEEP_OPEN,
      PhoneTexts.STOP, PhoneTexts.STOPPING, PhoneTexts.CHECKED, PhoneTexts.BACKUP_CHECKED, PhoneTexts.WORLD_KIND, PhoneTexts.FROM_WORLD_FILE,
      PhoneTexts.OPEN_IN_MINECRAFT, PhoneTexts.OPEN_IN_MINECRAFT_HINT, PhoneTexts.SHARE_BACKUP, PhoneTexts.SHARE_WORLD_FILE, PhoneTexts.SAVE_COPY, PhoneTexts.DONE,
      PhoneTexts.BACK, PhoneTexts.CANCEL, PhoneTexts.TRY_AGAIN, PhoneTexts.CHOOSE_FILE, PhoneTexts.BACKUP_READY_TITLE, PhoneTexts.BACKUP_READY,
      PhoneTexts.ONLY_ON_PHONE_LABEL, PhoneTexts.ONLY_ON_PHONE, PhoneTexts.WORLD_FILE_MADE, PhoneTexts.OPENING_TITLE, PhoneTexts.OPENING_BODY,
      PhoneTexts.HANDED_OVER_LABEL, PhoneTexts.HANDED_OVER_TITLE, PhoneTexts.HANDED_OVER_BODY, PhoneTexts.HANDED_OVER_HELP, PhoneTexts.NOT_TAKEN_LABEL,
      PhoneTexts.NOT_TAKEN_TITLE, PhoneTexts.NOT_TAKEN_BODY, PhoneTexts.askKindBody(""), PhoneTexts.askKindBody("x"), PhoneTexts.fileName(""),
      PhoneTexts.storedKind("a.gpb"), PhoneTexts.storedKind("a.mcworld"), PhoneTexts.storedKind("a"), PhoneTexts.deleteTitle("x"), PhoneTexts.worldSize(1, 1),
      PhoneTexts.madeAt("2026-01-02T03:04:05Z"), PhoneTexts.moreFiles(2), PhoneTexts.step(null), PhoneTexts.step(Checking), PhoneTexts.step(Writing),
      PhoneTexts.step(CheckingNewFile), PhoneTexts.jobTitle(CheckBackup(file("a"))), PhoneTexts.jobTitle(MakeBackup(file("a"))),
      PhoneTexts.jobTitle(MakeWorldFile(backup("a")))
    ];
    final notices:Array<Notice> = [
      SelectionCancelled, Stopped, Saved("x"), NothingSaved, SaveFailed, ShareFailed, Deleted("x"), DeleteFailed, ArrivedWhileBusy, WorkWasStopped(""), WorkWasStopped("x")
    ];
    same(Type.getEnumConstructs(Notice).length, 10, "The test has each message.");
    for (notice in notices)
      texts.push(PhoneTexts.notice(notice));
    for (problem in problems()) {
      final text = PhoneTexts.problem(problem);
      texts.push(text.title);
      texts.push(text.happened);
      texts.push(text.next);
    }
    for (problem in [NotAFile, SeveralFiles, NotReadable, ArrivalProblem.TooLarge]) {
      final text = PhoneTexts.arrival(problem);
      texts.push(text.title);
      texts.push(text.happened);
      texts.push(text.next);
    }
    for (text in texts) {
      check(text.length > 0, "No text is empty.");
      final words = ~/[^a-z]+/g.split(text.toLowerCase());
      for (word in words)
        for (forbidden in FORBIDDEN)
          check(word.indexOf(forbidden) != 0 || (forbidden == "sha" && StringTools.startsWith(word, "share")),
            'The word "$word" is not for this person, in: $text');
    }
    // The texts after a hand-over say what GameCarry cannot know.
    check(PhoneTexts.HANDED_OVER_BODY.indexOf("cannot see what Minecraft did") >= 0, "The hand-over says what GameCarry cannot see.");
    check(PhoneTexts.KEEP_SAFE_LIMIT.indexOf("no \"Export World\" button") >= 0, "The limit of Minecraft is said.");
    check(PhoneTexts.KEEP_SAFE_LIMIT.indexOf("Android lets no app read the worlds of another app") >= 0, "The limit of Android is said.");
  }

  static function smallTexts():Void {
    same(PhoneTexts.size(0), "0 bytes", "Zero bytes.");
    same(PhoneTexts.size(1023), "1023 bytes", "Below one KB.");
    same(PhoneTexts.size(1536), "1.5 KB", "One decimal place below 10.");
    same(PhoneTexts.size(12 * 1024 * 1024), "12 MB", "No decimal place from 10.");
    same(PhoneTexts.size(1.5 * 1024 * 1024 * 1024), "1.5 GB", "Above the range of an integer.");
    same(PhoneTexts.size(-1), "unknown size", "A negative size is unknown.");
    same(PhoneTexts.size(Math.NaN), "unknown size", "No number is unknown.");
    same(PhoneTexts.count(0), "0", "Zero.");
    same(PhoneTexts.count(999), "999", "Three digits.");
    same(PhoneTexts.count(1234567), "1,234,567", "Groups of three.");
    same(PhoneTexts.count(-5), "0", "A negative count is zero.");
    same(PhoneTexts.date("2026-01-02T03:04:05Z"), "2 January 2026", "A date.");
    same(PhoneTexts.date("2026-13-02T03:04:05Z"), "unknown date", "No month 13.");
    same(PhoneTexts.date("hello"), "unknown date", "No date.");
    same(PhoneTexts.date(""), "unknown date", "An empty date.");
    same(PhoneTexts.percent(0.999), 99, "Not 100 before the end.");
    same(PhoneTexts.percent(1), 100, "The end.");
    same(PhoneTexts.percent(7), 100, "Not above 100.");
    same(PhoneTexts.percent(-1), 0, "Not below 0.");
    same(PhoneTexts.percent(Math.NaN), 0, "No number is 0.");
    same(PhoneTexts.fileName("a.gpb"), "a.gpb", "A name stays.");
    same(PhoneTexts.worldSize(2048, 3), "World size: 2 KB in 3 files", "The size of a world.");
    same(PhoneTexts.worldSize(2048, 1), "World size: 2 KB in 1 file", "One file.");
  }

  static function start():M
    return PhoneFlow.initial();

  static function tell(model:M, event:E):M
    return PhoneFlow.reduce(model, event);

  static function file(name:String):FileFacts<String>
    return {document: 'document:$name', name: name, sizeBytes: 2048.0};

  static function backup(name:String):BackupFacts<String, String>
    return {
      checked: 'proof:$name',
      file: file(name),
      createdAt: "2026-01-02T03:04:05Z",
      worldBytes: 4096.0,
      worldFiles: 12,
      fromWorldFile: false
    };

  static function check(condition:Bool, message:String):Void {
    checks++;
    if (!condition)
      throw 'Failed: $message';
  }

  static function same<T>(actual:T, expected:T, message:String):Void {
    checks++;
    if (actual != expected && haxe.Serializer.run(actual) != haxe.Serializer.run(expected))
      throw 'Failed: $message\n  expected: $expected\n  actual:   $actual';
  }
}
