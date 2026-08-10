package gamecarry.ops.cml;

import caf.protocol.CafId;
import caf.protocol.ProvenanceRef;
import caf.protocol.ScopeRef;
import caf.protocol.SourceRef;
import gamecarry.ops.cml.GameCarrySystemMarkup.GameCarrySystemMarkupChild;

using StringTools;

/** Schema-owned inline-markup tags for `gamecarry.system@1`. **/
class GameCarrySystemHxxAuthoring {
	public static function gameCarrySystem(attr:{
		final id:CafId;
		final title:String;
		final owner:SourceRef;
		final scope:ScopeRef;
		final provenance:Array<ProvenanceRef>;
		final publicOriginId:CafId;
		final publicHostname:String;
		final children:Array<GameCarrySystemMarkupChild>;
	}):GameCarrySystemMarkup {
		return {
			id: attr.id,
			title: attr.title,
			owner: attr.owner,
			scope: attr.scope,
			provenance: attr.provenance,
			publicOriginId: attr.publicOriginId,
			publicHostname: attr.publicHostname,
			children: attr.children
		};
	}

	public static function application(attr:{
		final id:CafId;
		final sourceRef:CafId;
		final kind:ApplicationKind;
		final buildTaskRef:CafId;
		final artifactRole:ArtifactRole;
		final deployableRef:Null<CafId>;
	}):GameCarrySystemMarkupChild {
		return Application({
			id: attr.id,
			sourceRef: attr.sourceRef,
			kind: attr.kind,
			buildTaskRef: attr.buildTaskRef,
			artifactRole: attr.artifactRole,
			deployableRef: attr.deployableRef
		});
	}

	public static function route(attr:{final path:String; final targetDeployableRef:CafId;}):GameCarrySystemMarkupChild {
		return Route({path: attr.path, targetDeployableRef: attr.targetDeployableRef});
	}

	public static function authorityBoundary(attr:{@:children final value:String;}):GameCarrySystemMarkupChild {
		return AuthorityBoundary(attr.value.trim());
	}
}
