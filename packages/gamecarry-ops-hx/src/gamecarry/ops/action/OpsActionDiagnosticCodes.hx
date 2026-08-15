package gamecarry.ops.action;

import caf.protocol.DiagnosticCode;

/** Stable admission and evidence diagnostics for bounded operations. **/
class OpsActionDiagnosticCodes {
	public static final AuthenticationInvalid = DiagnosticCode.constant("CAF-GAMECARRY-ACTION-AUTHENTICATION-INVALID");
	public static final AuthorizationRejected = DiagnosticCode.constant("CAF-GAMECARRY-ACTION-AUTHORIZATION-REJECTED");
	public static final ApprovalActorMismatch = DiagnosticCode.constant("CAF-GAMECARRY-ACTION-APPROVAL-ACTOR-MISMATCH");
	public static final ActionInvalid = DiagnosticCode.constant("CAF-GAMECARRY-ACTION-INVALID");
	public static final EffectPolicyRejected = DiagnosticCode.constant("CAF-GAMECARRY-ACTION-EFFECT-POLICY-REJECTED");
	public static final EvidenceInvalid = DiagnosticCode.constant("CAF-GAMECARRY-ACTION-EVIDENCE-INVALID");
	public static final ProvenanceMismatch = DiagnosticCode.constant("CAF-GAMECARRY-ACTION-PROVENANCE-MISMATCH");
}
