package gamecarry.ops.cml;

import caf.cml.CmlCompiler;
import caf.protocol.AuthoredDocument;
import caf.protocol.CompiledDocumentArtifact;
import caf.protocol.Diagnostic;
import caf.protocol.Outcome;
import caf.schema.SchemaRegistry;

/** Compiles CML and enforces GameCarry's cross-declaration relationships. **/
class GameCarryWorkspaceCompiler {
	public static function compile(document:AuthoredDocument, registry:SchemaRegistry):Outcome<CompiledDocumentArtifact, Array<Diagnostic>> {
		return switch CmlCompiler.compile(document, registry) {
			case Ok(artifact):
				final diagnostics = GameCarryWorkspaceValidator.validate(artifact.document);
				diagnostics.length == 0 ? Ok(artifact) : Err(diagnostics);
			case Err(diagnostics): Err(diagnostics);
		}
	}
}
