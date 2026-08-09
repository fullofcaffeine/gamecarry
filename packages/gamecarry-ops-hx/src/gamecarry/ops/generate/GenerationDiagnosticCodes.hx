package gamecarry.ops.generate;

import caf.protocol.DiagnosticCode;

/** Stable diagnostics for deterministic generated-artifact admission. **/
class GenerationDiagnosticCodes {
	public static final EmptyRelease = DiagnosticCode.constant("CAF-GAMECARRY-GENERATE-EMPTY-RELEASE");
	public static final EntryDigestMismatch = DiagnosticCode.constant("CAF-GAMECARRY-GENERATE-ENTRY-DIGEST-MISMATCH");
	public static final EntryKindRejected = DiagnosticCode.constant("CAF-GAMECARRY-GENERATE-ENTRY-KIND-REJECTED");
	public static final EntryLimitExceeded = DiagnosticCode.constant("CAF-GAMECARRY-GENERATE-ENTRY-LIMIT-EXCEEDED");
	public static final EntryPathCollision = DiagnosticCode.constant("CAF-GAMECARRY-GENERATE-ENTRY-PATH-COLLISION");
	public static final EntryPathRejected = DiagnosticCode.constant("CAF-GAMECARRY-GENERATE-ENTRY-PATH-REJECTED");
	public static final EntrySizeExceeded = DiagnosticCode.constant("CAF-GAMECARRY-GENERATE-ENTRY-SIZE-EXCEEDED");
	public static final InputRejected = DiagnosticCode.constant("CAF-GAMECARRY-GENERATE-INPUT-REJECTED");
	public static final LineageInvalid = DiagnosticCode.constant("CAF-GAMECARRY-GENERATE-LINEAGE-INVALID");
}
