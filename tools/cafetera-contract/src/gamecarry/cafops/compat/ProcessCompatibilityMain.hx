package gamecarry.cafops.compat;

import caf.system.process_adapter_runtime.ProcessAdapterRuntimeModule;

/**
	Cold-compile proof for Cafetera's JavaScript-only process runtime surfaces.

	The general compatibility fixture runs on Haxe Eval. The process port uses
	`js.lib.Promise`, so this separate fixture compiles and runs on Node instead.
**/
class ProcessCompatibilityMain {
	static function main():Void {
		final inventory = [
			ContractShape.describe("caf.system.cafops.CafopsPreviewExecution"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewRunner"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewRunSummary"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewTerminalReceiptPort"),
			"process-adapter-runtime.module=" + ProcessAdapterRuntimeModule.manifest().id.toString(),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessAdapterRuntimeModule"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessExecutionPort"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessCancellation"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessAttemptRunResult"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessAttemptResult"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessAttemptStatus"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessSpawnObservation"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessOutputObservation"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessOutputDeliveryObservation"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessTerminationCause"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessCloseObservation"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessGroupObservation"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessLifecycleObservation"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessAttemptOperation"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessExecutableBinding"),
			ContractShape.describe("caf.system.process_adapter_runtime.ProcessAttemptLimits"),
			ContractShape.describe("caf.system.process_adapter_runtime.internal.ProcessRuntimeComposer"),
			ContractShape.describe("caf.system.process_adapter_runtime.internal.ProcessRuntimeComposition")
		];

		Sys.println(inventory.join("\n"));
	}
}
