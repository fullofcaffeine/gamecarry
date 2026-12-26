package gamecarry.cli.bundle;

import gamecarry.cli.bundle.CommandResult.CommandProblem;
import gamecarry.cli.bundle.CommandResult.LeftEntry;
import gamecarry.storage.StorageError;
import gamecarry.storage.StorageProvider;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import js.lib.Promise;
import js.node.Buffer;
import js.node.Crypto;
import tink.core.Outcome;

/**
 * Finds out before the long write if the disk can finish a backup.
 *
 * Why: the last step of a backup gives the checked file its name with a hard
 * link. A disk without hard links would refuse that step after all the work.
 *
 * What: the result is `null` when the disk can do it.
 *
 * How: the check stores one small file with the same steps as a backup, and
 * deletes exactly that file. So it asks the real question and has no list of
 * disk formats.
 */
class HardLinkCheck {
  public static function run(store:StorageProvider):Promise<Null<CommandProblem>> {
    final name = 'gamecarry-disk-check-${Crypto.randomBytes(8).toString("hex")}.tmp';
    return store.create({finalName: name, expectedSizeBytes: null}).then(created -> switch created {
      case Failure(problem): done(Problems.storage(problem));
      case Success(session):
        session.write(Buffer.from("GameCarry disk check\n", "utf8"))
          .then(written -> session.close().then(closed -> switch [written, closed] {
            case [Success(_), Success(_)]: store.atomicFinalize(session.partial).then(finalized -> switch finalized {
                case Failure(problem): remove(store, session.partial, left -> Problems.noHardLinks(problem, left));
                case Success(published):
                  final second = published.partial;
                  if (second == null)
                    remove(store, published.object, blocked);
                  else
                    remove(store, second, blocked).then(problem ->
                      problem == null ? remove(store, published.object, blocked) : done(problem));
              });
            case [Failure(problem), _] | [_, Failure(problem)]:
              remove(store, session.partial, left -> Problems.after(Problems.storage(problem), left));
          }));
    });
  }

  /** Deletes one file of this check. `problem` says what the check found so far. */
  static function remove(store:StorageProvider, object:StorageObjectRef,
      problem:Array<LeftEntry>->Null<CommandProblem>):Promise<Null<CommandProblem>>
    return (object.state == Partial ? store.deletePartial(object) : store.deleteFinal(object)).then(deleted ->
      done(problem(switch deleted {
        case Success(_): [];
        case Failure(_): [{
            name: object.objectId,
            kind: TemporaryFile,
            sizeBytes: null,
            message: "A small test file of GameCarry. You can delete it."
          }];
      })));

  static function blocked(left:Array<LeftEntry>):Null<CommandProblem>
    return left.length == 0
      ? null
      : Problems.make(Refused, "storage.cannotDelete", "GameCarry could not delete its own small test file.",
        "Look for another program that uses the folder, for example a virus scanner. Then run the command again.", [], left);

  static function done(problem:Null<CommandProblem>):Promise<Null<CommandProblem>>
    return Promise.resolve(problem);
}
