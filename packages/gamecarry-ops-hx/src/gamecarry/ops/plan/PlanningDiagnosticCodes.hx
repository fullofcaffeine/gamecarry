package gamecarry.ops.plan;

import caf.protocol.DiagnosticCode;

/** Stable diagnostics for product-local planning and approval policy. **/
class PlanningDiagnosticCodes {
	public static final FieldMissing = DiagnosticCode.constant("CAF-GAMECARRY-PLAN-FIELD-MISSING");
	public static final FieldInvalid = DiagnosticCode.constant("CAF-GAMECARRY-PLAN-FIELD-INVALID");
	public static final ArrayEmpty = DiagnosticCode.constant("CAF-GAMECARRY-PLAN-ARRAY-EMPTY");
	public static final DuplicateRef = DiagnosticCode.constant("CAF-GAMECARRY-PLAN-DUPLICATE-REF");
	public static final ArtifactInvalid = DiagnosticCode.constant("CAF-GAMECARRY-PLAN-ARTIFACT-INVALID");
	public static final ObservationStale = DiagnosticCode.constant("CAF-GAMECARRY-PLAN-OBSERVATION-STALE");
	public static final InputMismatch = DiagnosticCode.constant("CAF-GAMECARRY-PLAN-INPUT-MISMATCH");
	public static final EffectCeilingExceeded = DiagnosticCode.constant("CAF-GAMECARRY-PLAN-EFFECT-CEILING-EXCEEDED");
	public static final ApprovalInvalid = DiagnosticCode.constant("CAF-GAMECARRY-PLAN-APPROVAL-INVALID");
	public static final SensitiveValueRejected = DiagnosticCode.constant("CAF-GAMECARRY-PLAN-SENSITIVE-VALUE-REJECTED");
}
