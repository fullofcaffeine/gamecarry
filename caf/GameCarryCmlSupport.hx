package caf;

import caf.protocol.AuthoredDeclaration;
import caf.protocol.AuthorityClass;
import caf.protocol.CafId;
import caf.protocol.CafUri;
import caf.protocol.Outcome;
import caf.protocol.OwnershipTier;
import caf.protocol.ProvenanceRef;
import caf.protocol.ProvenanceRoleId;
import caf.protocol.SchemaRef;
import caf.protocol.ScopeRef;
import caf.protocol.ScopeRefs;
import caf.protocol.SourceRef;
import caf.protocol.WireValue;

/** Small authoring helpers; semantic schemas remain owned by their packages. **/
class GameCarryCmlSupport {
	public static function id(value:String):CafId {
		return switch CafId.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid GameCarry CML id: " + value;
		}
	}

	public static function uri(value:String):CafUri {
		return switch CafUri.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid GameCarry CML URI: " + value;
		}
	}

	public static function source(label:String, sourceUri:String):SourceRef {
		return {uri: uri(sourceUri), label: label};
	}

	public static function projectScope():ScopeRef {
		return ScopeRefs.project(id("caf:gamecarry:project:main"));
	}

	public static function provenance(owner:SourceRef):Array<ProvenanceRef> {
		return [{source: owner, role: provenanceRole("caf.provenance.authored-by"), digest: null}];
	}

	public static function declaration(id:CafId, schema:SchemaRef, source:SourceRef, scope:ScopeRef, provenance:Array<ProvenanceRef>,
			encoded:Outcome<WireValue, Array<caf.protocol.Diagnostic>>):AuthoredDeclaration {
		return {
			id: id,
			schema: schema,
			ownership: OwnershipTier.User,
			authority: AuthorityClass.Authored,
			scope: scope,
			source: source,
			provenance: provenance,
			value: wire(encoded),
			relations: []
		};
	}

	public static function wire(encoded:Outcome<WireValue, Array<caf.protocol.Diagnostic>>):WireValue {
		return switch encoded {
			case Ok(value): value;
			case Err(diagnostics):
				throw "GameCarry CML encoding failed: " + diagnostics.map(item -> item.code.toString()).join(",");
		}
	}

	static function provenanceRole(value:String):ProvenanceRoleId {
		return switch ProvenanceRoleId.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid GameCarry provenance role: " + value;
		}
	}
}
