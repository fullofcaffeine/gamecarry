import {Outcome} from "../../../../tink/core/Outcome.js"
import {Register} from "../../../../genes/Register.js"
import type {CatalogPage} from "../../../contracts/cloud/CatalogPage.js"
import type {RpcApplicationError} from "../../../contracts/cloud/RpcApplicationError.js"
import type {DeleteArchiveReceipt} from "../../../contracts/cloud/DeleteArchiveReceipt.js"
import type {GameCarryCloudService} from "../../service/GameCarryCloudService.js"
import type {GameCarryRpcHandlers, GameCarryHandlerOptions, GameCarryAuthorizedRpcContext} from "./GameCarryRpcTypes.js"
import type {CloudRequestCancellation} from "../../service/CloudRequestCancellation.js"
import type {CatalogInput} from "../../../contracts/cloud/CatalogInput.js"
import type {CloudCallResult} from "../../service/CloudCallResult.js"
import type {DeleteArchiveInput} from "../../../contracts/cloud/DeleteArchiveInput.js"

export function createGameCarryCloudHandlers(service: GameCarryCloudService): GameCarryRpcHandlers {
	const cancellationFor: ((signal: globalThis.AbortSignal | undefined) => CloudRequestCancellation) = function (signal: globalThis.AbortSignal | undefined) {
		return function () {
			const present: globalThis.AbortSignal | null = signal ?? null;
			if (present != null) {
				return present.aborted;
			} else {
				return false;
			};
		};
	};
	return {"catalog": function (options: GameCarryHandlerOptions<CatalogInput, GameCarryAuthorizedRpcContext>) {
		const cancellation: CloudRequestCancellation = cancellationFor(options.signal);
		return service.catalog(options.ctx.principal, options.input, cancellation).then(function (result: CloudCallResult<CatalogPage>) {
			switch (result._hx_index) {
				case 0: {
					const value: CatalogPage = result.value;
					return Outcome.Success<CatalogPage, RpcApplicationError>(value);
					break;
				}
				case 1: {
					const error: RpcApplicationError = result.error;
					return Outcome.Failure<CatalogPage, RpcApplicationError>(error);
					break;
				}
				case 2: {
					throw new globalThis.Error("The cloud call was cancelled.");
					break;
				}
				default: {
					throw "unreachable";
				}
			};
		});
	}, "deleteArchive": function (options: GameCarryHandlerOptions<DeleteArchiveInput, GameCarryAuthorizedRpcContext>) {
		const cancellation: CloudRequestCancellation = cancellationFor(options.signal);
		return service.deleteArchive(options.ctx.principal, options.ctx.requestId, options.input, cancellation).then(function (result: CloudCallResult<DeleteArchiveReceipt>) {
			switch (result._hx_index) {
				case 0: {
					const value: DeleteArchiveReceipt = result.value;
					return Outcome.Success<DeleteArchiveReceipt, RpcApplicationError>(value);
					break;
				}
				case 1: {
					const error: RpcApplicationError = result.error;
					return Outcome.Failure<DeleteArchiveReceipt, RpcApplicationError>(error);
					break;
				}
				case 2: {
					throw new globalThis.Error("The cloud call was cancelled.");
					break;
				}
				default: {
					throw "unreachable";
				}
			};
		});
	}};
}
//# sourceMappingURL=GameCarryCloudHandlers.ts.map
