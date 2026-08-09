package gamecarry.ops.generate;

import caf.protocol.ArtifactBytes;
import caf.protocol.AuthorityClass;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Outcome;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.CmlWireSafety.looksLikeLocalPath;
import caf.schema.CmlWireSafety.looksLikeSecret;
import caf.system.generated_artifact_lineage.GeneratedArtifactLineage;
import caf.system.generated_artifact_lineage.GeneratedArtifactLineageSchema;
import gamecarry.ops.generate.GenerationDiagnosticCodes.LineageInvalid;
import gamecarry.ops.generate.GenerationSupport.copied;
import gamecarry.ops.generate.GenerationSupport.digestBytes;
import haxe.io.Bytes;

/** Builds exact Caf artifact bytes plus an unambiguous one-output lineage. **/
class GeneratedArtifactFactory {
	public static function build(spec:GeneratedArtifactSpec, content:Bytes):Outcome<GeneratedOutput, Array<Diagnostic>> {
		final contentDigest = digestBytes(content);
		if (spec.artifactAuthority != AuthorityClass.Derived) {
			return Err([
				DiagnosticTools.errorCode(LineageInvalid, "generated artifact authority must be derived")
			]);
		}
		if (spec.inputRefs.length != 1 || spec.inputDigests.length != 1 || spec.inputRoleRefs.length != 1) {
			return Err([
				DiagnosticTools.errorCode(LineageInvalid, "one generated lineage record must bind exactly one input identity, digest, and role")
			]);
		}
		final sourceUri = spec.artifactSource.uri == null ? "" : spec.artifactSource.uri.toString();
		if (looksLikeSecret(spec.artifactSource.label)
			|| looksLikeSecret(sourceUri)
			|| looksLikeLocalPath(spec.artifactSource.label)
			|| looksLikeLocalPath(sourceUri)
			|| looksLikeSecret(spec.artifactLocator.toString())
			|| looksLikeLocalPath(spec.artifactLocator.toString())
			|| hasUnsafeProvenance(spec.artifactProvenance)) {
			return Err([
				DiagnosticTools.errorCode(LineageInvalid, "generated artifact metadata contains a secret-like or machine-local value")
			]);
		}
		final lineage:GeneratedArtifactLineage = {
			id: spec.lineageId,
			title: spec.title,
			owner: spec.artifactSource,
			scope: spec.scope,
			purpose: spec.purpose,
			generatorRef: spec.generatorRef,
			generatorVersionRef: spec.generatorVersionRef,
			inputRefs: spec.inputRefs.copy(),
			inputDigests: spec.inputDigests.copy(),
			inputRoleRefs: spec.inputRoleRefs.copy(),
			sourceAuthorityRefs: spec.sourceAuthorityRefs.copy(),
			outputArtifactRefs: [spec.artifactLocator],
			outputDigests: [contentDigest],
			outputMediaTypeRefs: [spec.outputMediaTypeRef],
			outputRoleRefs: [spec.outputRoleRef],
			ownershipPolicyRefs: spec.ownershipPolicyRefs.copy(),
			materializationPolicyRefs: spec.materializationPolicyRefs.copy(),
			expectedReceiptRefs: spec.expectedReceiptRefs.copy(),
			expectedValidatorRefs: spec.expectedValidatorRefs.copy(),
			readinessLabelRefs: spec.readinessLabelRefs.copy(),
			authorityBoundary: spec.authorityBoundary,
			forbiddenClaims: spec.forbiddenClaims.copy(),
			nonGoals: spec.nonGoals.copy(),
			migrationOrDeletionPlan: spec.migrationOrDeletionPlan,
			provenance: spec.provenance.copy()
		};
		final lineageBytes = switch GeneratedArtifactLineageSchema.lineage().encode(lineage) {
			case Ok(wire): switch CanonicalJsonCodec.stringifyDocument(wire) {
					case Ok(json): Bytes.ofString(json);
					case Err(diagnostics): return Err(diagnostics);
				}
			case Err(diagnostics): return Err(diagnostics);
		};
		final lineageDigest = digestBytes(lineageBytes);
		final artifact:caf.protocol.Artifact = {
			id: spec.artifactId,
			schema: spec.artifactSchema,
			ownership: spec.artifactOwnership,
			authority: spec.artifactAuthority,
			source: spec.artifactSource,
			mediaType: spec.artifactMediaType,
			digest: contentDigest,
			locator: spec.artifactLocator,
			lineage: [lineageDigest],
			provenance: spec.artifactProvenance.copy()
		};
		return switch ArtifactBytes.create(artifact, content) {
			case Ok(verified): Ok({
					artifact: verified,
					lineage: lineage,
					lineageBytes: copied(lineageBytes),
					lineageDigest: lineageDigest
				});
			case Err(diagnostics): Err(diagnostics);
		}
	}

	static function hasUnsafeProvenance(values:Array<caf.protocol.ProvenanceRef>):Bool {
		for (value in values) {
			final uri = value.source.uri == null ? "" : value.source.uri.toString();
			if (looksLikeSecret(value.source.label.toLowerCase())
				|| looksLikeLocalPath(value.source.label)
				|| looksLikeSecret(uri.toLowerCase())
				|| looksLikeLocalPath(uri))
				return true;
		}
		return false;
	}
}
