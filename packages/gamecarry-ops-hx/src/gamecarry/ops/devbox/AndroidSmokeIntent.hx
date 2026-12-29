package gamecarry.ops.devbox;

import caf.protocol.CafId;
import caf.protocol.CompiledDeclaration;
import caf.protocol.SchemaRef;
import caf.protocol.WireValue;
import caf.system.test_strategy.TestStrategySchema.testLaneFromWire;
import caf.system.test_strategy.TestStrategySchema.testLaneRef;
import caf.system.tool_plan.ToolPlanSchema;
import caf.workflows.GameCarryVerification;

/** Optional requirements from the same compiled workspace as the report digest. **/
typedef AndroidSmokeIntent = {
	final laneRef:CafId;
	final toolFamilyRefs:Array<CafId>;
}

/** The pinned profile schema has no lane binding. Join only the two exact GameCarry declarations. **/
function androidSmokeIntent(declarations:Array<CompiledDeclaration>):AndroidSmokeIntent {
	final profileId = GameCarryDevboxSelections.androidSmokeProfileRef().toString();
	final laneId = GameCarryVerification.AndroidSmokeLane.toString();
	final profile = switch ToolPlanSchema.decodeDevboxProfile(valueOf(declarations, profileId, ToolPlanSchema.devboxProfileRef())) {
		case Ok(value): value;
		case Err(_): throw "invalid Android smoke profile";
	};
	final lane = switch testLaneFromWire(valueOf(declarations, laneId, testLaneRef())) {
		case Ok(value): value;
		case Err(_): throw "invalid Android smoke lane";
	};
	if (profile.id.toString() != profileId || lane.lane.toString() != laneId || lane.selection.length != 1
		|| lane.selection[0] != "pnpm:root:test:smoke:mobile:android")
		throw "Android smoke declarations do not match the selected lane";
	final tools = profile.expectedToolFamilyRefs.copy();
	tools.sort((left, right) -> {
		final a = left.toString();
		final b = right.toString();
		return a == b ? 0 : a < b ? -1 : 1;
	});
	return {laneRef: lane.lane, toolFamilyRefs: tools};
}

private function valueOf(declarations:Array<CompiledDeclaration>, id:String, schema:SchemaRef):WireValue {
	for (item in declarations)
		if (item.id.toString() == id && item.schema.id.toString() == schema.id.toString() && item.schema.version == schema.version)
			return item.value;
	throw "missing or incompatible Android smoke declaration: " + id;
}
