package gamecarry.engine.bundle;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifest.BundleProjectionValidation;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.ContractOrdering.compareStrings;
import gamecarry.engine.bundle.BundleWriterTypes.BundleCompression;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadExpectation;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWritePlan;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWritePlanResult;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteProblem;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteProblemKind;
import tink.core.Outcome;

/** Pure admission step for one deterministic streaming ZIP attempt. */
class BundleWriterPlanner {
  public static function prepare(manifest:BundleManifest, creationReceipt:BundleCreationReceipt,
      compression:BundleCompression):BundleWritePlanResult {
    final lifecycle = BundleManifestCodec.validateLifecycle({
      manifest: manifest,
      creationReceipt: creationReceipt,
      verificationReceipt: null,
      publicationReceipt: null
    });
    return switch lifecycle {
      case Rejected(_): Failure(new BundleWriteProblem(BundleWriteProblemKind.RequestInvalid));
      case Decoded(owned):
        final payloads = payloadExpectations(owned.manifest);
        payloads.sort((left, right) -> compareStrings(left.archivePath, right.archivePath));
        Success(new BundleWritePlan(compression, owned.manifest, owned.creationReceipt, payloads));
    };
  }

  static function payloadExpectations(manifest:BundleManifest):Array<BundlePayloadExpectation> {
    final result:Array<BundlePayloadExpectation> = [];
    for (artifact in manifest.artifacts) {
      for (entry in artifact.rawEntries)
        result.push({archivePath: entry.archivePath, sizeBytes: entry.sizeBytes, sha256: entry.sha256});
      for (projection in artifact.portableProjections)
        if (projection.validation == BundleProjectionValidation.Passed)
          for (entry in projection.entries)
            result.push({archivePath: entry.archivePath, sizeBytes: entry.sizeBytes, sha256: entry.sha256});
    }
    return result;
  }
}
