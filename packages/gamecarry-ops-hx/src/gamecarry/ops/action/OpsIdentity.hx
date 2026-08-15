package gamecarry.ops.action;

import caf.protocol.Digest;
import caf.protocol.Outcome;
import caf.protocol.ProvenanceRef;
import caf.protocol.ProvenanceRoleId;
import gamecarry.auth.AuthenticatedContext;
import haxe.crypto.Sha256;

/**
	Projects one verified GameCarry principal into redacted Caf provenance.

	The raw principal ID never enters an action, event, artifact, or receipt. Its
	stable digest lets an approval name the same authenticated actor without
	exposing account data.
**/
class OpsIdentity {
	public static function provenance(context:AuthenticatedContext<String>):Outcome<ProvenanceRef, Array<caf.protocol.Diagnostic>> {
		if (StringTools.trim(context.principal.id).length == 0) {
			return Err([
				caf.protocol.DiagnosticTools.errorCode(OpsActionDiagnosticCodes.AuthenticationInvalid,
					"authenticated operator identity must not be empty")
			]);
		}
		final digest = switch Digest.create("sha256:" + Sha256.encode("gamecarry.ops.operator.v1\n" + context.principal.id)) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		final role = switch ProvenanceRoleId.create("gamecarry.ops.authenticated-operator") {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		return Ok({
			source: {uri: null, label: "authenticated GameCarry operator"},
			role: role,
			digest: digest
		});
	}

	public static function same(left:ProvenanceRef, right:ProvenanceRef):Bool {
		final leftUri = left.source.uri == null ? "" : left.source.uri.toString();
		final rightUri = right.source.uri == null ? "" : right.source.uri.toString();
		final leftDigest = left.digest == null ? "" : left.digest.toString();
		final rightDigest = right.digest == null ? "" : right.digest.toString();
		return left.source.label == right.source.label
			&& leftUri == rightUri
			&& left.role.toString() == right.role.toString()
			&& leftDigest == rightDigest;
	}
}
