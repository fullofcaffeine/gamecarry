import {CloudCallResult} from "./CloudCallResult.js"
import {Register} from "../../../genes/Register.js"
import type {CatalogPage} from "../../contracts/cloud/CatalogPage.js"
import type {RpcApplicationError} from "../../contracts/cloud/RpcApplicationError.js"
import type {DeleteArchiveReceipt} from "../../contracts/cloud/DeleteArchiveReceipt.js"
import type {CloudArchiveStore, CloudArchiveDeleteCommand, CloudArchiveDeleteObservation, CloudArchiveCatalogResult, CloudArchiveOwnershipResult, CloudArchiveDeleteResult} from "./CloudArchiveStore.js"
import type {Principal} from "../../auth/Principal.js"
import type {CatalogInput} from "../../contracts/cloud/CatalogInput.js"
import type {CloudRequestCancellation} from "./CloudRequestCancellation.js"
import type {DeleteArchiveInput} from "../../contracts/cloud/DeleteArchiveInput.js"

/**
 * Account-scoped archive catalogue and deletion application service.
 *
 * Authentication creates the principal before this service runs. This service
 * still checks archive ownership before it permits the delete mutation. The
 * store must then enforce ownership, expected digest, and idempotency atomically.
 */
export class GameCarryCloudService extends Register.inherits() {
	constructor(store: CloudArchiveStore) {
		super(store);
	}
	declare store: CloudArchiveStore;
	[Register.new](...args: never[]): void;
	[Register.new](store: CloudArchiveStore): void {
		this.store = store;
	}
	catalog(principal: Principal<string>, input: CatalogInput, cancellation: CloudRequestCancellation): globalThis.Promise<CloudCallResult<CatalogPage>> {
		if (cancellation()) {
			return globalThis.Promise.resolve(CloudCallResult.Cancelled);
		};
		return this.store.catalog(principal.id, input.cursor, input.limit, cancellation).then(function (result: CloudArchiveCatalogResult) {
			switch (result._hx_index) {
				case 0: {
					const value: CatalogPage = result.value;
					return CloudCallResult.Succeeded<CatalogPage>(value);
					break;
				}
				case 1: {
					return CloudCallResult.Failed<CatalogPage>(GameCarryCloudService.error("CATALOG_UNAVAILABLE", "backoff"));
					break;
				}
				case 2: {
					return CloudCallResult.Cancelled;
					break;
				}
				default: {
					throw "unreachable";
				}
			};
		});
	}
	deleteArchive(principal: Principal<string>, requestId: string, input: DeleteArchiveInput, cancellation: CloudRequestCancellation): globalThis.Promise<CloudCallResult<DeleteArchiveReceipt>> {
		if (cancellation()) {
			return globalThis.Promise.resolve(CloudCallResult.Cancelled);
		};
		const command: CloudArchiveDeleteCommand = {"accountId": principal.id, "archiveId": input.archiveId, "expectedManifestDigest": input.expectedManifestDigest, "idempotencyKey": input.idempotencyKey, "requestId": requestId};
		const _gthis: GameCarryCloudService = this;
		return this.store.inspectDeletion(command, cancellation).then(function (ownership: CloudArchiveOwnershipResult) {
			switch (ownership._hx_index) {
				case 0: {
					const manifestDigest: string = ownership.manifestDigest;
					if (manifestDigest != input.expectedManifestDigest) {
						return globalThis.Promise.resolve(CloudCallResult.Failed<DeleteArchiveReceipt>(GameCarryCloudService.error("ARCHIVE_DIGEST_CONFLICT", "userAction")));
					} else {
						return _gthis.deleteOwned(command, input, cancellation);
					};
					break;
				}
				case 1: {
					const observation: CloudArchiveDeleteObservation = ownership.observation;
					return globalThis.Promise.resolve(CloudCallResult.Succeeded<DeleteArchiveReceipt>(GameCarryCloudService.receipt(input, observation)));
					break;
				}
				case 2: {
					return globalThis.Promise.resolve(CloudCallResult.Failed<DeleteArchiveReceipt>(GameCarryCloudService.error("ARCHIVE_NOT_FOUND", "never")));
					break;
				}
				case 3: {
					return globalThis.Promise.resolve(CloudCallResult.Failed<DeleteArchiveReceipt>(GameCarryCloudService.error("ARCHIVE_ACCESS_DENIED", "never")));
					break;
				}
				case 4: {
					return globalThis.Promise.resolve(CloudCallResult.Failed<DeleteArchiveReceipt>(GameCarryCloudService.error("ARCHIVE_IDEMPOTENCY_CONFLICT", "userAction")));
					break;
				}
				case 5: {
					return globalThis.Promise.resolve(CloudCallResult.Failed<DeleteArchiveReceipt>(GameCarryCloudService.error("ARCHIVE_DELETE_FAILED", "backoff")));
					break;
				}
				case 6: {
					return globalThis.Promise.resolve(CloudCallResult.Cancelled);
					break;
				}
				default: {
					throw "unreachable";
				}
			};
		});
	}
	deleteOwned(command: CloudArchiveDeleteCommand, input: DeleteArchiveInput, cancellation: CloudRequestCancellation): globalThis.Promise<CloudCallResult<DeleteArchiveReceipt>> {
		if (cancellation()) {
			return globalThis.Promise.resolve(CloudCallResult.Cancelled);
		};
		return this.store.deleteExact(command, cancellation).then(function (result: CloudArchiveDeleteResult) {
			switch (result._hx_index) {
				case 0: {
					const observation: CloudArchiveDeleteObservation = result.observation;
					return CloudCallResult.Succeeded<DeleteArchiveReceipt>(GameCarryCloudService.receipt(input, observation));
					break;
				}
				case 1: {
					return CloudCallResult.Failed<DeleteArchiveReceipt>(GameCarryCloudService.error("ARCHIVE_NOT_FOUND", "never"));
					break;
				}
				case 2: {
					const _g: string = result.observedManifestDigest;
					return CloudCallResult.Failed<DeleteArchiveReceipt>(GameCarryCloudService.error("ARCHIVE_DIGEST_CONFLICT", "userAction"));
					break;
				}
				case 3: {
					return CloudCallResult.Failed<DeleteArchiveReceipt>(GameCarryCloudService.error("ARCHIVE_IDEMPOTENCY_CONFLICT", "userAction"));
					break;
				}
				case 4:case 5: {
					return CloudCallResult.Failed<DeleteArchiveReceipt>(GameCarryCloudService.error("ARCHIVE_DELETE_FAILED", "backoff"));
					break;
				}
				case 6: {
					return CloudCallResult.Cancelled;
					break;
				}
				default: {
					throw "unreachable";
				}
			};
		});
	}
	static receipt(input: DeleteArchiveInput, observation: CloudArchiveDeleteObservation): DeleteArchiveReceipt {
		return {"formatVersion": Register.unsafeCast<'gamecarry.archive-delete-receipt@1'>("gamecarry.archive-delete-receipt@1"), "operationId": observation.operationId, "idempotencyKey": input.idempotencyKey, "archiveId": input.archiveId, "expectedManifestDigest": input.expectedManifestDigest, "observedManifestDigest": observation.observedManifestDigest, "deleted": true, "finishedAt": observation.finishedAt};
	}
	static error(code: "ARCHIVE_ACCESS_DENIED" | "ARCHIVE_DELETE_FAILED" | "ARCHIVE_DIGEST_CONFLICT" | "ARCHIVE_IDEMPOTENCY_CONFLICT" | "ARCHIVE_NOT_FOUND" | "AUTH_REQUIRED" | "CATALOG_UNAVAILABLE" | "INTERNAL" | "INVALID_INPUT", retry: "backoff" | "immediate" | "never" | "userAction"): RpcApplicationError {
		return {"formatVersion": Register.unsafeCast<'gamecarry.rpc-error@1'>("gamecarry.rpc-error@1"), "code": code, "message": "The cloud operation did not complete.", "retry": retry, "details": [], "issues": []};
	}
	static get __name__(): string {
		return "gamecarry.cloud.service.GameCarryCloudService"
	}
	get __class__(): Function {
		return GameCarryCloudService
	}
}
Register.setHxClass("gamecarry.cloud.service.GameCarryCloudService", GameCarryCloudService);

Register.seedProtoField(GameCarryCloudService, "store");

//# sourceMappingURL=GameCarryCloudService.ts.map
