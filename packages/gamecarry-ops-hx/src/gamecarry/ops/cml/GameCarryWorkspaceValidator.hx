package gamecarry.ops.cml;

import caf.protocol.CafId;
import caf.protocol.CompiledDeclaration;
import caf.protocol.CompiledDocument;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Ordering.compareDiagnostics;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.ReferenceMissing;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.ReferenceSchemaMismatch;

/** Validates the product-specific relationships between compiled declarations. **/
class GameCarryWorkspaceValidator {
	public static function validate(document:CompiledDocument):Array<Diagnostic> {
		final diagnostics:Array<Diagnostic> = [];
		final byId = declarationsById(document.declarations);
		final systemDeclaration = findBySchema(document.declarations, GameCarrySystemSchema.ref().id.toString());
		final profileDeclaration = findBySchema(document.declarations, GameCarryOpsProfileSchema.ref().id.toString());
		if (systemDeclaration == null) {
			diagnostics.push(DiagnosticTools.errorCode(ReferenceMissing, "GameCarry workspace is missing its system declaration"));
		}
		if (profileDeclaration == null) {
			diagnostics.push(DiagnosticTools.errorCode(ReferenceMissing, "GameCarry workspace is missing its operations profile declaration"));
		}
		if (systemDeclaration != null && profileDeclaration != null) {
			final system = switch GameCarrySystemSchema.decode(systemDeclaration.value) {
				case Ok(value): value;
				case Err(errors):
					append(diagnostics, errors);
					null;
			};
			if (system != null) {
				validateSystemTopology(system, diagnostics);
				validateProfile(profileDeclaration, systemDeclaration, byId, diagnostics);
			}
		}
		diagnostics.sort(compareDiagnostics);
		return diagnostics;
	}

	static function validateProfile(profileDeclaration:CompiledDeclaration, systemDeclaration:CompiledDeclaration, byId:Map<String, CompiledDeclaration>,
			diagnostics:Array<Diagnostic>):Void {
		final profile = switch GameCarryOpsProfileSchema.decode(profileDeclaration.value) {
			case Ok(value): value;
			case Err(errors):
				append(diagnostics, errors);
				return;
		};
		validateRef(profile.systemRef, GameCarrySystemSchema.ref().id.toString(), byId, diagnostics);
		if (profile.systemRef.toString() != systemDeclaration.id.toString()) {
			diagnostics.push(DiagnosticTools.errorCode(ReferenceSchemaMismatch,
				"operations profile must select the workspace system declaration: " + systemDeclaration.id.toString()));
		}
		validateRefs(profile.devboxProfileRefs, "caf.devbox.profile", byId, diagnostics);
	}

	static function validateSystemTopology(system:GameCarrySystem, diagnostics:Array<Diagnostic>):Void {
		var rootTarget:Null<String> = null;
		var downloadTarget:Null<String> = null;
		for (route in system.routes) {
			if (route.path == "/") {
				rootTarget = route.targetDeployableRef.toString();
			}
			if (route.path == "/download") {
				downloadTarget = route.targetDeployableRef.toString();
			}
		}
		if (rootTarget == null || downloadTarget == null) {
			diagnostics.push(DiagnosticTools.errorCode(ReferenceMissing, "GameCarry system must declare both / and /download"));
		} else if (rootTarget != downloadTarget) {
			diagnostics.push(DiagnosticTools.errorCode(ReferenceSchemaMismatch, "GameCarry / and /download routes must share one deployable"));
		}
	}

	static function validateRefs(refs:Array<CafId>, expectedSchema:String, byId:Map<String, CompiledDeclaration>, diagnostics:Array<Diagnostic>):Void {
		for (ref in refs) {
			validateRef(ref, expectedSchema, byId, diagnostics);
		}
	}

	static function validateRef(ref:CafId, expectedSchema:String, byId:Map<String, CompiledDeclaration>, diagnostics:Array<Diagnostic>):Void {
		final declaration = byId.get(ref.toString());
		if (declaration == null) {
			diagnostics.push(DiagnosticTools.errorCode(ReferenceMissing, "selected declaration is missing: " + ref.toString()));
		} else if (declaration.schema.id.toString() != expectedSchema) {
			diagnostics.push(DiagnosticTools.errorCode(ReferenceSchemaMismatch,
				"selected declaration " + ref.toString() + " must use schema " + expectedSchema));
		}
	}

	static function declarationsById(declarations:Array<CompiledDeclaration>):Map<String, CompiledDeclaration> {
		final result = new Map<String, CompiledDeclaration>();
		for (declaration in declarations) {
			result.set(declaration.id.toString(), declaration);
		}
		return result;
	}

	static function findBySchema(declarations:Array<CompiledDeclaration>, schemaId:String):Null<CompiledDeclaration> {
		for (declaration in declarations) {
			if (declaration.schema.id.toString() == schemaId) {
				return declaration;
			}
		}
		return null;
	}

	static function append(target:Array<Diagnostic>, values:Array<Diagnostic>):Void {
		for (value in values) {
			target.push(value);
		}
	}
}
