import {CloudCallResult} from "./CloudCallResult.js"
import {Register} from "../../../genes/Register.js"

/**
 * Account-scoped archive catalogue and deletion application service.
 *
 * Authentication creates the principal before this service runs. This service
 * still checks archive ownership before it permits the delete mutation. The
 * store must then enforce ownership, expected digest, and idempotency atomically.
 */
export const GameCarryCloudService = Register.hxClasses()["gamecarry.cloud.service.GameCarryCloudService"] =
class GameCarryCloudService extends Register.inherits() {
	[Register.new](store) {
		this.store = store;
	}
	catalog(principal, input, cancellation) {
		if (cancellation()) {
			return Promise.resolve(CloudCallResult.Cancelled);
		};
		return this.store.catalog(principal.id, input.cursor, input.limit, cancellation).then(function (result) {
			switch (result._hx_index) {
				case 0:
					const value = result.value;
					return CloudCallResult.Succeeded(value);
					break
				case 1:
					return CloudCallResult.Failed(GameCarryCloudService.error("CATALOG_UNAVAILABLE", "backoff"));
					break
				case 2:
					return CloudCallResult.Cancelled;
					break
			};
		});
	}
	deleteArchive(principal, requestId, input, cancellation) {
		if (cancellation()) {
			return Promise.resolve(CloudCallResult.Cancelled);
		};
		const command = {"accountId": principal.id, "archiveId": input.archiveId, "expectedManifestDigest": input.expectedManifestDigest, "idempotencyKey": input.idempotencyKey, "requestId": requestId};
		const _gthis = this;
		return this.store.inspectDeletion(command, cancellation).then(function (ownership) {
			switch (ownership._hx_index) {
				case 0:
					const manifestDigest = ownership.manifestDigest;
					if (manifestDigest != input.expectedManifestDigest) {
						return Promise.resolve(CloudCallResult.Failed(GameCarryCloudService.error("ARCHIVE_DIGEST_CONFLICT", "userAction")));
					} else {
						return _gthis.deleteOwned(command, input, cancellation);
					};
					break
				case 1:
					const observation = ownership.observation;
					return Promise.resolve(CloudCallResult.Succeeded(GameCarryCloudService.receipt(input, observation)));
					break
				case 2:
					return Promise.resolve(CloudCallResult.Failed(GameCarryCloudService.error("ARCHIVE_NOT_FOUND", "never")));
					break
				case 3:
					return Promise.resolve(CloudCallResult.Failed(GameCarryCloudService.error("ARCHIVE_ACCESS_DENIED", "never")));
					break
				case 4:
					return Promise.resolve(CloudCallResult.Failed(GameCarryCloudService.error("ARCHIVE_IDEMPOTENCY_CONFLICT", "userAction")));
					break
				case 5:
					return Promise.resolve(CloudCallResult.Failed(GameCarryCloudService.error("ARCHIVE_DELETE_FAILED", "backoff")));
					break
				case 6:
					return Promise.resolve(CloudCallResult.Cancelled);
					break
			};
		});
	}
	deleteOwned(command, input, cancellation) {
		if (cancellation()) {
			return Promise.resolve(CloudCallResult.Cancelled);
		};
		return this.store.deleteExact(command, cancellation).then(function (result) {
			switch (result._hx_index) {
				case 0:
					const observation = result.observation;
					return CloudCallResult.Succeeded(GameCarryCloudService.receipt(input, observation));
					break
				case 1:
					return CloudCallResult.Failed(GameCarryCloudService.error("ARCHIVE_NOT_FOUND", "never"));
					break
				case 2:
					const _g = result.observedManifestDigest;
					return CloudCallResult.Failed(GameCarryCloudService.error("ARCHIVE_DIGEST_CONFLICT", "userAction"));
					break
				case 3:
					return CloudCallResult.Failed(GameCarryCloudService.error("ARCHIVE_IDEMPOTENCY_CONFLICT", "userAction"));
					break
				case 4:case 5:
					return CloudCallResult.Failed(GameCarryCloudService.error("ARCHIVE_DELETE_FAILED", "backoff"));
					break
				case 6:
					return CloudCallResult.Cancelled;
					break
			};
		});
	}
	static receipt(input, observation) {
		return {"formatVersion": "gamecarry.archive-delete-receipt@1", "operationId": observation.operationId, "idempotencyKey": input.idempotencyKey, "archiveId": input.archiveId, "expectedManifestDigest": input.expectedManifestDigest, "observedManifestDigest": observation.observedManifestDigest, "deleted": true, "finishedAt": observation.finishedAt};
	}
	static error(code, retry) {
		return {"formatVersion": "gamecarry.rpc-error@1", "code": code, "message": "The cloud operation did not complete.", "retry": retry, "details": [], "issues": []};
	}
	static get __name__() {
		return "gamecarry.cloud.service.GameCarryCloudService"
	}
	get __class__() {
		return GameCarryCloudService
	}
}
GameCarryCloudService.prototype.store = null;

//# sourceMappingURL=GameCarryCloudService.js.map
