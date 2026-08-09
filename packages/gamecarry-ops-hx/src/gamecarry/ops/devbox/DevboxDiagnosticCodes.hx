package gamecarry.ops.devbox;

import caf.protocol.DiagnosticCode;

/** Stable diagnostics for desired toolsets and native devbox observations. **/
class DevboxDiagnosticCodes {
	public static final FieldMissing:DiagnosticCode = DiagnosticCode.constant("CAF-GAMECARRY-DEVBOX-FIELD-MISSING");
	public static final FieldInvalid:DiagnosticCode = DiagnosticCode.constant("CAF-GAMECARRY-DEVBOX-FIELD-INVALID");
	public static final ArrayEmpty:DiagnosticCode = DiagnosticCode.constant("CAF-GAMECARRY-DEVBOX-ARRAY-EMPTY");
	public static final DuplicateRef:DiagnosticCode = DiagnosticCode.constant("CAF-GAMECARRY-DEVBOX-DUPLICATE-REF");
	public static final SensitiveValueRejected:DiagnosticCode = DiagnosticCode.constant("CAF-GAMECARRY-DEVBOX-SENSITIVE-VALUE-REJECTED");
	public static final InputMismatch:DiagnosticCode = DiagnosticCode.constant("CAF-GAMECARRY-DEVBOX-INPUT-MISMATCH");
}
