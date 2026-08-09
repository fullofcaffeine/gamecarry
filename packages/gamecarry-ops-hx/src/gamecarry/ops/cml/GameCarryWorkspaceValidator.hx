package gamecarry.ops.cml;

import caf.protocol.CafId;
import caf.protocol.CompiledDeclaration;
import caf.protocol.CompiledDocument;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Ordering.compareDiagnostics;
import caf.protocol.Outcome;
import caf.system.ops_intent.OpsIntentSchema;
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
				validateProfile(profileDeclaration, systemDeclaration, system, byId, diagnostics);
			}
		}
		diagnostics.sort(compareDiagnostics);
		return diagnostics;
	}

	static function validateProfile(profileDeclaration:CompiledDeclaration, systemDeclaration:CompiledDeclaration, system:GameCarrySystem,
			byId:Map<String, CompiledDeclaration>, diagnostics:Array<Diagnostic>):Void {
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
		validateRefs(profile.infraProfileRefs, "caf.infra.profile", byId, diagnostics);
		validateRefs(profile.buildProfileRefs, "caf.ops.build-profile", byId, diagnostics);
		validateRefs(profile.deployIntentRefs, "caf.ops.deploy-intent", byId, diagnostics);
		validateRefs(profile.healthCheckIntentRefs, "caf.ops.health-check-intent", byId, diagnostics);
		validateRefs(profile.rollbackIntentRefs, "caf.ops.rollback-intent", byId, diagnostics);
		validateRefs(profile.devboxProfileRefs, "caf.devbox.profile", byId, diagnostics);
		final deployables = [
			for (application in system.applications)
				if (application.deployableRef != null) application.deployableRef.toString()
		];
		validateOperationTargets(profile.buildProfileRefs, "caf.ops.build-profile", deployables, byId, diagnostics);
		validateOperationTargets(profile.deployIntentRefs, "caf.ops.deploy-intent", deployables, byId, diagnostics);
		validateOperationTargets(profile.healthCheckIntentRefs, "caf.ops.health-check-intent", deployables, byId, diagnostics);
		validateOperationTargets(profile.rollbackIntentRefs, "caf.ops.rollback-intent", deployables, byId, diagnostics);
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

	static function validateOperationTargets(refs:Array<CafId>, schema:String, deployables:Array<String>, byId:Map<String, CompiledDeclaration>,
			diagnostics:Array<Diagnostic>):Void {
		for (ref in refs) {
			final declaration = byId.get(ref.toString());
			if (declaration != null && declaration.schema.id.toString() == schema) {
				final target = operationTarget(declaration, schema, diagnostics);
				if (target != null && deployables.indexOf(target) < 0) {
					diagnostics.push(DiagnosticTools.errorCode(ReferenceSchemaMismatch,
						"operation " + ref.toString() + " must target a GameCarry deployable"));
				}
			}
		}
	}

	static function operationTarget(declaration:CompiledDeclaration, schema:String, diagnostics:Array<Diagnostic>):Null<String> {
		final outcome = switch schema {
			case "caf.ops.build-profile": mapTarget(OpsIntentSchema.decodeBuildProfile(declaration.value));
			case "caf.ops.deploy-intent": mapTarget(OpsIntentSchema.decodeDeployIntent(declaration.value));
			case "caf.ops.health-check-intent": mapTarget(OpsIntentSchema.decodeHealthCheckIntent(declaration.value));
			case "caf.ops.rollback-intent": mapTarget(OpsIntentSchema.decodeRollbackIntent(declaration.value));
			case _: Ok(null);
		};
		return switch outcome {
			case Ok(value): value;
			case Err(errors):
				append(diagnostics, errors);
				null;
		};
	}

	static function mapTarget<T:{final targetRef:CafId;}>(outcome:Outcome<T, Array<Diagnostic>>):Outcome<Null<String>, Array<Diagnostic>> {
		return switch outcome {
			case Ok(value): Ok(value.targetRef.toString());
			case Err(errors): Err(errors);
		};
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
