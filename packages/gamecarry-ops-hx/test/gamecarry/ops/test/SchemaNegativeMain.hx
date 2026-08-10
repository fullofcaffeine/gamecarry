package gamecarry.ops.test;

import caf.Workspace;
import caf.apps.GameCarryApps;
import caf.modules.CafeteraSources;
import caf.protocol.AuthoredDeclaration;
import caf.protocol.AuthoredDocument;
import caf.protocol.AuthorityClass;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticCode;
import caf.protocol.Outcome;
import caf.protocol.WireField;
import caf.protocol.WireValue;
import caf.schema.SchemaRegistry;
import caf.schema.SchemaWireTools.fieldValue;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.FieldInvalid;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.PortableValueRequired;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.ReferenceMissing;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.ReferenceSchemaMismatch;
import gamecarry.ops.cml.GameCarryOpsProfileSchema;
import gamecarry.ops.cml.GameCarrySystemSchema;
import gamecarry.ops.cml.GameCarrySystemMarkup.GameCarrySystemMarkupChild;
import gamecarry.ops.cml.GameCarrySystemMarkupAuthoring;
import gamecarry.ops.cml.GameCarryWorkspaceCompiler;

/** Fail-closed controls for untrusted authored wire and workspace relationships. **/
class SchemaNegativeMain {
	static function main():Void {
		final registry = registry();
		final systemWire = encodedSystem();
		final forbiddenFields:Array<WireField> = [
			{name: "command", value: StringValue("deploy")},
			{name: "port", value: NumberValue("443")},
			{name: "providerId", value: StringValue("provider-123")},
			{name: "status", value: StringValue("healthy")},
			{name: "metadata", value: ObjectValue([])},
			{name: "receipt", value: ObjectValue([])},
			{name: "observation", value: ObjectValue([])}
		];
		for (field in forbiddenFields) {
			expectCode(GameCarrySystemSchema.validate(addField(systemWire, field)), FieldInvalid, field.name);
		}
		expectCode(GameCarrySystemSchema.validate(addField(systemWire, {name: "rawSecret", value: StringValue("token=not-a-real-secret")})),
			PortableValueRequired, "raw secret");
		expectCode(GameCarrySystemSchema.validate(addField(systemWire, {name: "hostPath", value: StringValue("/etc/gamecarry")})), PortableValueRequired,
			"host path");
		expectCode(GameCarrySystemSchema.validate(addField(systemWire, {name: "hostIp", value: StringValue("192.0.2.10")})), PortableValueRequired, "host IP");
		expectRejected(GameCarrySystemSchema.validate(replaceRouteTarget(systemWire, "/download", "caf:gamecarry:deployable:missing")), "unknown route target");
		expectRejected(GameCarrySystemSchema.validate(addCliDeployable(systemWire)), "CLI deployable");

		final profileWire = switch GameCarryOpsProfileSchema.codec().encode(caf.infra.GameCarryOperations.profile()) {
			case Ok(value): value;
			case Err(_): throw "positive profile did not encode";
		};
		expectCode(GameCarryOpsProfileSchema.validate(addField(profileWire, {name: "rawSecret", value: StringValue("password=not-real")})),
			PortableValueRequired, "profile raw secret");

		final markup = GameCarryApps.markup();
		expectOutcomeCode(GameCarrySystemMarkupAuthoring.systemFromMarkup({
			id: markup.id,
			title: markup.title,
			owner: markup.owner,
			scope: markup.scope,
			provenance: markup.provenance,
			publicOriginId: markup.publicOriginId,
			publicHostname: markup.publicHostname,
			children: markup.children.concat([
				gamecarry.ops.cml.GameCarrySystemMarkup.GameCarrySystemMarkupChild.AuthorityBoundary("duplicate authority")
			])
		}), FieldInvalid, "duplicate markup authority boundary");
		expectOutcomeCode(GameCarrySystemMarkupAuthoring.systemFromMarkup({
			id: markup.id,
			title: markup.title,
			owner: markup.owner,
			scope: markup.scope,
			provenance: markup.provenance,
			publicOriginId: markup.publicOriginId,
			publicHostname: markup.publicHostname,
			children: markup.children.filter(child -> switch child {
				case GameCarrySystemMarkupChild.AuthorityBoundary(_): false;
				case _: true;
			})
		}), FieldInvalid, "missing markup authority boundary");

		expectWorkspaceCode(documentWithBuildSelection("caf:gamecarry:build-profile:missing"), registry, ReferenceMissing, "missing selected declaration");
		expectWorkspaceCode(documentWithBuildSelection("caf:gamecarry:infra-profile:production"), registry, ReferenceSchemaMismatch,
			"selected declaration schema mismatch");
		expectWorkspaceCode(documentWithDeclarationField("caf.ops.build-profile", "targetRef", StringValue("caf:gamecarry:system:main")), registry,
			ReferenceSchemaMismatch, "operation target mismatch");
		expectWorkspaceCode(documentWithoutDownload(), registry, ReferenceMissing, "missing /download route");

		final nativeDocument = replaceFirstAuthority(Workspace.document(), AuthorityClass.Native);
		switch GameCarryWorkspaceCompiler.compile(nativeDocument, registry) {
			case Ok(_):
				throw "native authority must not compile as authored CML";
			case Err(_):
		}
		Sys.print('{"negativeFixtures":20}');
	}

	static function registry():SchemaRegistry {
		return switch SchemaRegistry.create(CafeteraSources.schemaHandlers()) {
			case Ok(value): value;
			case Err(_): throw "negative fixture registry failed";
		};
	}

	static function encodedSystem():WireValue {
		return switch GameCarrySystemSchema.codec().encode(GameCarryApps.cml()) {
			case Ok(value): value;
			case Err(_): throw "positive system did not encode";
		};
	}

	static function documentWithBuildSelection(selected:String):AuthoredDocument {
		return replaceProfileBuildSelection(Workspace.document(), selected);
	}

	static function documentWithDeclarationField(schemaId:String, fieldName:String, replacement:WireValue):AuthoredDocument {
		final document = Workspace.document();
		final declarations = [
			for (declaration in document.declarations)
				declaration.schema.id.toString() == schemaId ? copyDeclaration(declaration, replaceField(declaration.value, fieldName, replacement),
					declaration.authority) : declaration
		];
		return {
			schema: document.schema,
			id: document.id,
			imports: document.imports,
			declarations: declarations
		};
	}

	static function documentWithoutDownload():AuthoredDocument {
		final document = Workspace.document();
		final declarations = [
			for (declaration in document.declarations)
				if (declaration.schema.id.toString() == "gamecarry.system") copyDeclaration(declaration,
					replaceField(declaration.value, "routes", removeDownloadRoute(declaration.value)), declaration.authority) else declaration
		];
		return {
			schema: document.schema,
			id: document.id,
			imports: document.imports,
			declarations: declarations
		};
	}

	static function replaceProfileBuildSelection(document:AuthoredDocument, selected:String):AuthoredDocument {
		final declarations = [
			for (declaration in document.declarations)
				if (declaration.schema.id.toString() == "gamecarry.ops.profile") copyDeclaration(declaration,
					replaceField(declaration.value, "buildProfileRefs", ArrayValue([StringValue(selected)])), declaration.authority) else declaration
		];
		return {
			schema: document.schema,
			id: document.id,
			imports: document.imports,
			declarations: declarations
		};
	}

	static function replaceFirstAuthority(document:AuthoredDocument, authority:AuthorityClass):AuthoredDocument {
		final declarations = document.declarations.copy();
		declarations[0] = copyDeclaration(declarations[0], declarations[0].value, authority);
		return {
			schema: document.schema,
			id: document.id,
			imports: document.imports,
			declarations: declarations
		};
	}

	static function copyDeclaration(declaration:AuthoredDeclaration, value:WireValue, authority:AuthorityClass):AuthoredDeclaration {
		return {
			id: declaration.id,
			schema: declaration.schema,
			ownership: declaration.ownership,
			authority: authority,
			scope: declaration.scope,
			source: declaration.source,
			provenance: declaration.provenance,
			value: value,
			relations: declaration.relations
		};
	}

	static function addField(value:WireValue, field:WireField):WireValue {
		return switch value {
			case ObjectValue(fields): ObjectValue(fields.concat([field]));
			case _: throw "fixture root must be an object";
		};
	}

	static function replaceField(value:WireValue, name:String, replacement:WireValue):WireValue {
		return switch value {
			case ObjectValue(fields): ObjectValue([
					for (field in fields)
						field.name == name ? {name: field.name, value: replacement} : field
				]);
			case _: throw "fixture value must be an object";
		};
	}

	static function replaceRouteTarget(value:WireValue, path:String, target:String):WireValue {
		return switch value {
			case ObjectValue(fields): ObjectValue([
					for (field in fields)
						field.name == "routes" ? {name: field.name, value: replaceRouteArray(field.value, path, target)} : field
				]);
			case _: throw "system fixture must be an object";
		};
	}

	static function replaceRouteArray(value:WireValue, path:String, target:String):WireValue {
		return switch value {
			case ArrayValue(routes): ArrayValue([
					for (route in routes)
						if (fieldString(route, "path") == path) replaceField(route, "targetDeployableRef", StringValue(target)) else route
				]);
			case _: throw "routes fixture must be an array";
		};
	}

	static function removeDownloadRoute(value:WireValue):WireValue {
		return switch value {
			case ObjectValue(fields):
				final routes = switch fieldValue(fields, "routes") {
					case ArrayValue(items): ArrayValue(items.filter(item -> fieldString(item, "path") != "/download"));
					case _: throw "routes fixture must be an array";
				};
				routes;
			case _: throw "system fixture must be an object";
		};
	}

	static function addCliDeployable(value:WireValue):WireValue {
		return switch value {
			case ObjectValue(fields): ObjectValue([
					for (field in fields)
						field.name == "applications" ? {name: field.name, value: addCliDeployableToArray(field.value)} : field
				]);
			case _: throw "system fixture must be an object";
		};
	}

	static function addCliDeployableToArray(value:WireValue):WireValue {
		return switch value {
			case ArrayValue(applications): ArrayValue([
					for (application in applications)
						if (fieldString(application,
							"kind") == "local-cli") replaceField(application, "deployableRef",
								StringValue("caf:gamecarry:deployable:cli-server")) else application
				]);
			case _: throw "applications fixture must be an array";
		};
	}

	static function fieldString(value:WireValue, name:String):String {
		return switch value {
			case ObjectValue(fields):
				var result = "";
				for (field in fields) {
					if (field.name == name) {
						result = switch field.value {
							case StringValue(text): text;
							case _: "";
						};
					}
				}
				result;
			case _: "";
		};
	}

	static function expectRejected(diagnostics:Array<Diagnostic>, label:String):Void {
		if (diagnostics.length == 0) {
			throw label + " should be rejected";
		}
	}

	static function expectCode(diagnostics:Array<Diagnostic>, code:DiagnosticCode, label:String):Void {
		for (diagnostic in diagnostics) {
			if (diagnostic.code.toString() == code.toString()) {
				return;
			}
		}
		throw label + " should emit " + code.toString();
	}

	static function expectOutcomeCode<T>(outcome:Outcome<T, Array<Diagnostic>>, code:DiagnosticCode, label:String):Void {
		switch outcome {
			case Ok(_): throw label + " should be rejected";
			case Err(diagnostics): expectCode(diagnostics, code, label);
		}
	}

	static function expectWorkspaceCode(document:AuthoredDocument, registry:SchemaRegistry, code:DiagnosticCode, label:String):Void {
		switch GameCarryWorkspaceCompiler.compile(document, registry) {
			case Ok(_):
				throw label + " should be rejected by the production compiler";
			case Err(diagnostics):
				expectCode(diagnostics, code, label);
		}
	}
}
