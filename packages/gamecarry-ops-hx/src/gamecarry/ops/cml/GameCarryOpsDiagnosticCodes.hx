package gamecarry.ops.cml;

import caf.protocol.DiagnosticCode;

/** Stable diagnostics owned by the product-local operations schemas. **/
class GameCarryOpsDiagnosticCodes {
	public static final FieldMissing = DiagnosticCode.constant("CAF-GAMECARRY-OPS-FIELD-MISSING");
	public static final FieldInvalid = DiagnosticCode.constant("CAF-GAMECARRY-OPS-FIELD-INVALID");
	public static final ArrayEmpty = DiagnosticCode.constant("CAF-GAMECARRY-OPS-ARRAY-EMPTY");
	public static final DuplicateRef = DiagnosticCode.constant("CAF-GAMECARRY-OPS-DUPLICATE-REF");
	public static final PortableValueRequired = DiagnosticCode.constant("CAF-GAMECARRY-OPS-PORTABLE-VALUE-REQUIRED");
	public static final ReferenceInvalid = DiagnosticCode.constant("CAF-GAMECARRY-OPS-REFERENCE-INVALID");
	public static final ReferenceMissing = DiagnosticCode.constant("CAF-GAMECARRY-OPS-REFERENCE-MISSING");
	public static final ReferenceSchemaMismatch = DiagnosticCode.constant("CAF-GAMECARRY-OPS-REFERENCE-SCHEMA-MISMATCH");
}
