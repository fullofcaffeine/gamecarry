package gamecarry.ops.cml;

import caf.protocol.CafId;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Outcome;
import caf.protocol.Ordering.compareStrings;
import caf.protocol.ProtocolWire;
import caf.protocol.SchemaRef;
import caf.protocol.WireField;
import caf.protocol.WireValue;
import caf.protocol.WireValueTools;
import caf.schema.SchemaWireTools.field;
import caf.schema.SchemaWireTools.fieldValue;
import caf.schema.SchemaWireTools.idField;
import caf.schema.SchemaWireTools.provenanceArrayField;
import caf.schema.SchemaWireTools.scopeField;
import caf.schema.SchemaWireTools.schemaRef;
import caf.schema.SchemaWireTools.sourceField;
import caf.schema.SchemaWireTools.stringField;
import caf.schema.SchemaWireTools.validateAllowedFields;
import caf.schema.SchemaWireTools.validateCafIdValue;
import caf.schema.SchemaWireTools.validateCommonOwnedFields;
import caf.schema.SchemaWireTools.validateNoDuplicateFields;
import caf.schema.SchemaWireTools.validateTextField;
import caf.schema.SchemaWireTools.requireFields;
import caf.schema.SimpleSchema;
import gamecarry.ops.cml.AuthoredSchemaWire.sortDiagnostics;
import gamecarry.ops.cml.AuthoredSchemaWire.validatePortableValues;
import gamecarry.ops.cml.AuthoredSchemaWire.wireCodes;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.ArrayEmpty;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.DuplicateRef;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.FieldInvalid;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.ReferenceInvalid;

/** Closed `gamecarry.system@1` codec and validator. **/
class GameCarrySystemSchema {
	/** Returns the stable public schema identity. **/
	public static function ref():SchemaRef {
		return schemaRef("gamecarry.system", 1);
	}

	/**
		Returns the schema handler used by Cafetera's canonical CML compiler.

		The handler validates authored topology only. It cannot inspect an app,
		build an artifact, publish a route, or observe a server.
	**/
	public static function codec():SimpleSchema<GameCarrySystem> {
		return new SimpleSchema<GameCarrySystem>(ref().id, ref().version, encode, WireValueTools.normalize, null, decode, validate);
	}

	/** Encodes typed product topology into canonical CML wire data. **/
	public static function encode(value:GameCarrySystem):Outcome<WireValue, Array<Diagnostic>> {
		final applications = value.applications.copy();
		applications.sort((left, right) -> compareStrings(left.id.toString(), right.id.toString()));
		final routes = value.routes.copy();
		routes.sort((left, right) -> compareStrings(left.path, right.path));
		return Ok(ObjectValue([
			field("applications", ArrayValue([for (application in applications) applicationWire(application)])),
			field("authorityBoundary", StringValue(value.authorityBoundary)),
			field("id", StringValue(value.id.toString())),
			field("owner", ProtocolWire.sourceToWire(value.owner)),
			field("provenance", ArrayValue([for (item in value.provenance) ProtocolWire.provenanceToWire(item)])),
			field("publicHostname", StringValue(value.publicHostname)),
			field("publicOriginId", StringValue(value.publicOriginId.toString())),
			field("routes", ArrayValue([for (route in routes) routeWire(route)])),
			field("scope", ProtocolWire.scopeToWire(value.scope)),
			field("title", StringValue(value.title))
		]));
	}

	/** Decodes already untrusted wire data only after the complete closed schema validates. **/
	public static function decode(value:WireValue):Outcome<GameCarrySystem, Array<Diagnostic>> {
		final diagnostics = validate(value);
		if (diagnostics.length > 0) {
			return Err(diagnostics);
		}
		return switch value {
			case ObjectValue(fields):
				Ok({
					id: idField(fields, "id"),
					title: stringField(fields, "title"),
					owner: sourceField(fields, "owner"),
					scope: scopeField(fields, "scope"),
					provenance: provenanceArrayField(fields, "provenance"),
					applications: decodeApplications(fields),
					publicOriginId: idField(fields, "publicOriginId"),
					publicHostname: stringField(fields, "publicHostname"),
					routes: decodeRoutes(fields),
					authorityBoundary: stringField(fields, "authorityBoundary")
				});
			case _:
				Err([DiagnosticTools.errorCode(FieldInvalid, "gamecarry.system must be an object")]);
		}
	}

	/** Rejects unknown fields, invalid refs, duplicate routes, and non-portable values. **/
	public static function validate(value:WireValue):Array<Diagnostic> {
		final diagnostics:Array<Diagnostic> = [];
		validateNoDuplicateFields(value, "gamecarry.system", wireCodes(), diagnostics);
		validatePortableValues(value, "gamecarry.system", diagnostics);
		switch value {
			case ObjectValue(fields):
				final names = rootFields();
				validateAllowedFields(fields, names, "gamecarry.system", wireCodes(), diagnostics);
				requireFields(fields, names, "gamecarry.system", wireCodes(), diagnostics);
				validateCommonOwnedFields(fields, "gamecarry.system", wireCodes(), diagnostics);
				validateCafIdValue(fieldValue(fields, "publicOriginId"), "gamecarry.system.publicOriginId", wireCodes(), diagnostics);
				validateHostname(fields, diagnostics);
				validateTextField(fields, "authorityBoundary", "gamecarry.system", wireCodes(), diagnostics);
				validateApplications(fieldValue(fields, "applications"), diagnostics);
				validateRoutes(fieldValue(fields, "routes"), deployableRefs(fieldValue(fields, "applications")), diagnostics);
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "gamecarry.system must be an object"));
		}
		return sortDiagnostics(diagnostics);
	}

	static function applicationWire(value:ApplicationSpec):WireValue {
		return ObjectValue([
			field("artifactRole", StringValue(value.artifactRole)),
			field("buildTaskRef", StringValue(value.buildTaskRef.toString())),
			field("deployableRef", value.deployableRef == null ? NullValue : StringValue(value.deployableRef.toString())),
			field("id", StringValue(value.id.toString())),
			field("kind", StringValue(value.kind)),
			field("sourceRef", StringValue(value.sourceRef.toString()))
		]);
	}

	static function routeWire(value:PublicRouteSpec):WireValue {
		return ObjectValue([
			field("path", StringValue(value.path)),
			field("targetDeployableRef", StringValue(value.targetDeployableRef.toString()))
		]);
	}

	static function validateApplications(value:Null<WireValue>, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case ArrayValue(items):
				if (items.length == 0) {
					diagnostics.push(DiagnosticTools.errorCode(ArrayEmpty, "gamecarry.system.applications must contain at least one item"));
				}
				final ids:Array<String> = [];
				final builds:Array<String> = [];
				final deployables:Array<String> = [];
				for (index in 0...items.length) {
					final label = "gamecarry.system.applications[" + index + "]";
					switch items[index] {
						case ObjectValue(fields):
							final names = applicationFields();
							validateAllowedFields(fields, names, label, wireCodes(), diagnostics);
							requireFields(fields, names, label, wireCodes(), diagnostics);
							validateCafIdValue(fieldValue(fields, "id"), label + ".id", wireCodes(), diagnostics);
							validateCafIdValue(fieldValue(fields, "sourceRef"), label + ".sourceRef", wireCodes(), diagnostics);
							validateCafIdValue(fieldValue(fields, "buildTaskRef"), label + ".buildTaskRef", wireCodes(), diagnostics);
							validateApplicationKind(fieldValue(fields, "kind"), label, diagnostics);
							validateArtifactRole(fieldValue(fields, "artifactRole"), label, diagnostics);
							validateOptionalId(fieldValue(fields, "deployableRef"), label + ".deployableRef", diagnostics);
							validateApplicationSemantics(fields, label, diagnostics);
							collectUnique(fieldValue(fields, "id"), label + ".id", ids, diagnostics);
							collectUnique(fieldValue(fields, "buildTaskRef"), label + ".buildTaskRef", builds, diagnostics);
							collectUnique(fieldValue(fields, "deployableRef"), label + ".deployableRef", deployables, diagnostics);
						case _:
							diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + " must be an object"));
					}
				}
			case null:
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "gamecarry.system.applications must be an array"));
		}
	}

	static function validateRoutes(value:Null<WireValue>, deployables:Array<String>, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case ArrayValue(items):
				if (items.length == 0) {
					diagnostics.push(DiagnosticTools.errorCode(ArrayEmpty, "gamecarry.system.routes must contain at least one item"));
				}
				final paths:Array<String> = [];
				for (index in 0...items.length) {
					final label = "gamecarry.system.routes[" + index + "]";
					switch items[index] {
						case ObjectValue(fields):
							final names = routeFields();
							validateAllowedFields(fields, names, label, wireCodes(), diagnostics);
							requireFields(fields, names, label, wireCodes(), diagnostics);
							validateRoutePath(fieldValue(fields, "path"), label, paths, diagnostics);
							validateCafIdValue(fieldValue(fields, "targetDeployableRef"), label + ".targetDeployableRef", wireCodes(), diagnostics);
							switch fieldValue(fields, "targetDeployableRef") {
								case StringValue(raw):
									if (deployables.indexOf(raw) < 0) {
										diagnostics.push(DiagnosticTools.errorCode(ReferenceInvalid,
											label + ".targetDeployableRef does not name an application deployable: " + raw));
									}
								case _:
							}
						case _:
							diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + " must be an object"));
					}
				}
			case null:
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "gamecarry.system.routes must be an array"));
		}
	}

	static function validateHostname(fields:Array<WireField>, diagnostics:Array<Diagnostic>):Void {
		validateTextField(fields, "publicHostname", "gamecarry.system", wireCodes(), diagnostics);
		switch fieldValue(fields, "publicHostname") {
			case StringValue(value):
				if (value.indexOf(":") >= 0 || value.indexOf("/") >= 0 || value.indexOf(" ") >= 0 || value.indexOf(".") <= 0) {
					diagnostics.push(DiagnosticTools.errorCode(FieldInvalid,
						"gamecarry.system.publicHostname must be a hostname without scheme, port, or path"));
				}
			case _:
		}
	}

	static function validateRoutePath(value:Null<WireValue>, label:String, paths:Array<String>, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case StringValue(path):
				if (!StringTools.startsWith(path, "/")
					|| (path.length > 1 && StringTools.endsWith(path, "/"))
					|| path.indexOf("//") >= 0
					|| path.indexOf("..") >= 0
					|| path.indexOf("?") >= 0
					|| path.indexOf("#") >= 0) {
					diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + ".path must be a canonical public route path"));
				}
				if (paths.indexOf(path) >= 0) {
					diagnostics.push(DiagnosticTools.errorCode(DuplicateRef, "gamecarry.system.routes contains duplicate path: " + path));
				}
				paths.push(path);
			case null:
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + ".path must be text"));
		}
	}

	static function validateApplicationKind(value:Null<WireValue>, label:String, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case StringValue(ApplicationKind.StaticWeb | ApplicationKind.WebRendererProof | ApplicationKind.LocalCli):
			case null:
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + ".kind is not a supported application kind"));
		}
	}

	static function validateArtifactRole(value:Null<WireValue>, label:String, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case StringValue(ArtifactRole.StaticSiteRelease | ArtifactRole.RendererProofBundle | ArtifactRole.CliPackage):
			case null:
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + ".artifactRole is not a supported artifact role"));
		}
	}

	static function validateApplicationSemantics(fields:Array<WireField>, label:String, diagnostics:Array<Diagnostic>):Void {
		final valid = switch [fieldValue(fields, "kind"), fieldValue(fields, "artifactRole"), fieldValue(fields, "deployableRef")] {
			case [StringValue(ApplicationKind.StaticWeb), StringValue(ArtifactRole.StaticSiteRelease), StringValue(_)]: true;
			case [StringValue(ApplicationKind.WebRendererProof), StringValue(ArtifactRole.RendererProofBundle), NullValue]: true;
			case [StringValue(ApplicationKind.LocalCli), StringValue(ArtifactRole.CliPackage), NullValue]: true;
			case _: false;
		};
		if (!valid) {
			diagnostics.push(DiagnosticTools.errorCode(FieldInvalid,
				label + " must use the artifact and deployable posture declared for its application kind"));
		}
	}

	static function validateOptionalId(value:Null<WireValue>, label:String, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case NullValue | null:
			case other:
				validateCafIdValue(other, label, wireCodes(), diagnostics);
		}
	}

	static function collectUnique(value:Null<WireValue>, label:String, seen:Array<String>, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case StringValue(raw):
				if (seen.indexOf(raw) >= 0) {
					diagnostics.push(DiagnosticTools.errorCode(DuplicateRef, label + " repeats: " + raw));
				}
				seen.push(raw);
			case _:
		}
	}

	static function deployableRefs(value:Null<WireValue>):Array<String> {
		final values:Array<String> = [];
		switch value {
			case ArrayValue(items):
				for (item in items) {
					switch item {
						case ObjectValue(fields):
							switch fieldValue(fields, "deployableRef") {
								case StringValue(raw): values.push(raw);
								case _:
							}
						case _:
					}
				}
			case _:
		}
		return values;
	}

	static function decodeApplications(fields:Array<WireField>):Array<ApplicationSpec> {
		return switch fieldValue(fields, "applications") {
			case ArrayValue(items): [for (item in items) decodeApplication(item)];
			case _: [];
		}
	}

	static function decodeApplication(value:WireValue):ApplicationSpec {
		return switch value {
			case ObjectValue(fields): {
					id: idField(fields, "id"),
					sourceRef: idField(fields, "sourceRef"),
					kind: applicationKind(stringField(fields, "kind")),
					buildTaskRef: idField(fields, "buildTaskRef"),
					artifactRole: artifactRole(stringField(fields, "artifactRole")),
					deployableRef: optionalId(fieldValue(fields, "deployableRef"))
				};
			case _: throw "validated application must be an object";
		}
	}

	static function decodeRoutes(fields:Array<WireField>):Array<PublicRouteSpec> {
		return switch fieldValue(fields, "routes") {
			case ArrayValue(items): [
					for (item in items)
						switch item {
							case ObjectValue(routeFields):
								{
									path: stringField(routeFields, "path"),
									targetDeployableRef: idField(routeFields, "targetDeployableRef")
								};
							case _:
								throw "validated route must be an object";
						}
				];
			case _: [];
		}
	}

	static function optionalId(value:Null<WireValue>):Null<CafId> {
		return switch value {
			case StringValue(raw): switch CafId.create(raw) {
					case Ok(id): id;
					case Err(_): throw "validated optional CafId is invalid";
				};
			case _: null;
		}
	}

	static function applicationKind(value:String):ApplicationKind {
		return switch value {
			case "static-web": ApplicationKind.StaticWeb;
			case "web-renderer-proof": ApplicationKind.WebRendererProof;
			case "local-cli": ApplicationKind.LocalCli;
			case _: throw "validated application kind is invalid";
		}
	}

	static function artifactRole(value:String):ArtifactRole {
		return switch value {
			case "static-site-release": ArtifactRole.StaticSiteRelease;
			case "renderer-proof-bundle": ArtifactRole.RendererProofBundle;
			case "cli-package": ArtifactRole.CliPackage;
			case _: throw "validated artifact role is invalid";
		}
	}

	static function rootFields():Array<String> {
		return [
			"applications",
			"authorityBoundary",
			"id",
			"owner",
			"provenance",
			"publicHostname",
			"publicOriginId",
			"routes",
			"scope",
			"title"
		];
	}

	static function applicationFields():Array<String> {
		return ["artifactRole", "buildTaskRef", "deployableRef", "id", "kind", "sourceRef"];
	}

	static function routeFields():Array<String> {
		return ["path", "targetDeployableRef"];
	}

}
