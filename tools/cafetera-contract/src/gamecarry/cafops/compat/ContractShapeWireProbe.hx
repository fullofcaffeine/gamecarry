package gamecarry.cafops.compat;

/** Proves that enum-abstract wire values participate in compatibility output. */
enum abstract ContractShapeWireProbe(String) from String to String {
	var Example = #if gamecarry_cafops_changed_wire_probe "changed" #else "stable" #end;
}
