package gamecarry.engine.bundle.test;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.engine.bundle.BundleWriterPlanner;
import gamecarry.engine.bundle.BundleWriterTypes.BundleCompression;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWritePlan;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteProblemKind;
import tink.core.Outcome;

/** Host-free checks for writer admission, ordering, and owned snapshots. */
class BundleWriterPlannerTest {
  public static function run():Void {
    final manifest = requireManifest(fixture("bundle-manifest.json"));
    final receipt = requireCreationReceipt(fixture("bundle-creation-receipt.json"));
    final plan = requirePlan(BundleWriterPlanner.prepare(manifest, receipt, BundleCompression.Store));
    final payloads = plan.payloads();
    assert(payloads.length == 2, "the plan must include every declared payload entry");
    assert(payloads[0].archivePath == "portable/world-1/world.mcworld"
      && payloads[1].archivePath == "raw/world-1/level.dat",
      "payload entries must use canonical path order");
    assert(plan.compression == BundleCompression.Store, "the plan must retain the closed compression choice");

    manifest.artifacts.splice(0, manifest.artifacts.length);
    receipt.warnings.push({code: "caller-mutation", artifactId: null, message: "must not cross admission"});
    payloads.splice(0, payloads.length);
    assert(plan.manifest().artifacts.length == 1 && plan.creationReceipt().warnings.length == 0
      && plan.payloads().length == 2,
      "the plan must not retain caller-owned manifest, receipt, or payload arrays");

    final wrongReceipt = requireCreationReceipt(
      StringTools.replace(fixture("bundle-creation-receipt.json"), '"emittedPayloadBytes": "10"', '"emittedPayloadBytes": "11"')
    );
    assertFailure(BundleWriterPlanner.prepare(
      requireManifest(fixture("bundle-manifest.json")), wrongReceipt, BundleCompression.Deflate
    ), BundleWriteProblemKind.RequestInvalid, "mismatched lifecycle");
  }

  static function requirePlan(result:gamecarry.engine.bundle.BundleWriterTypes.BundleWritePlanResult):BundleWritePlan
    return switch result {
      case Success(plan): plan;
      case Failure(problem): throw 'valid writer plan failed with ${problem.code}';
    };

  static function assertFailure(result:gamecarry.engine.bundle.BundleWriterTypes.BundleWritePlanResult,
      expected:BundleWriteProblemKind, label:String):Void
    switch result {
      case Success(_): throw '$label unexpectedly passed';
      case Failure(problem): assert(problem.kind == expected, '$label returned ${problem.code}');
    }

  static function requireManifest(json:String):BundleManifest
    return switch ContractCodec.bundleManifest(json) {
      case Decoded(value): value;
      case Rejected(error): throw 'manifest fixture failed at ${error.path}';
    };

  static function requireCreationReceipt(json:String):BundleCreationReceipt
    return switch ContractCodec.bundleCreationReceipt(json) {
      case Decoded(value): value;
      case Rejected(error): throw 'creation fixture failed at ${error.path}';
    };

  static function fixture(name:String):String {
    final value = haxe.Resource.getString(StringTools.replace(name, ".json", ""));
    if (value == null)
      throw 'missing fixture $name';
    return value;
  }

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}
