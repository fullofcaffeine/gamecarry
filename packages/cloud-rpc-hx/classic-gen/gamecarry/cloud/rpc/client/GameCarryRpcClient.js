import {GameCarryProcedureCatalog} from "../server/GameCarryProcedureCatalog.js"
import {httpLink, createTRPCUntypedClient, TRPCClientError} from "@trpc/client"
import {Outcome} from "../../../../tink/core/Outcome.js"
import {RpcCallError} from "./RpcCallError.js"
import {ExplicitRpcSchema} from "../schema/ExplicitRpcSchema.js"
import {RpcSchemaSupport} from "../schema/RpcSchemaSupport.js"
import {RpcApplicationErrorRpcSchema} from "../schema/RpcApplicationErrorRpcSchema.js"
import {HxOverrides} from "../../../../HxOverrides.js"
import {SafeRpcRecord} from "../schema/SafeRpcRecord.js"
import {Register} from "../../../../genes/Register.js"

/**
 * Typed Haxe facade over tRPC's official untyped client and `httpLink`.
 *
 * Input is encoded before dispatch. Successful output and public application
 * failures are decoded before trusted application code can observe them.
 */
export const GameCarryRpcClient = Register.hxClasses()["gamecarry.cloud.rpc.client.GameCarryRpcClient"] =
class GameCarryRpcClient extends Register.inherits() {
	[Register.new](client) {
		this.client = client;
	}
	catalog(input, signal) {
		const procedure = GameCarryProcedureCatalog.catalog();
		const _gthis = this;
		return GameCarryRpcClient.execute(procedure, input, signal, function (encoded, activeSignal) {
			if (activeSignal == null) {
				return _gthis.client.query(procedure.id, encoded);
			} else {
				return _gthis.client.query(procedure.id, encoded, {"signal": activeSignal});
			};
		});
	}
	deleteArchive(input, signal) {
		const procedure = GameCarryProcedureCatalog.deleteArchive();
		const _gthis = this;
		return GameCarryRpcClient.execute(procedure, input, signal, function (encoded, activeSignal) {
			if (activeSignal == null) {
				return _gthis.client.mutation(procedure.id, encoded);
			} else {
				return _gthis.client.mutation(procedure.id, encoded, {"signal": activeSignal});
			};
		});
	}
	static connect(url) {
		const link = httpLink({"url": url});
		return new GameCarryRpcClient(createTRPCUntypedClient({"links": [link]}));
	}
	static execute(procedure, input, signal, dispatch) {
		const _g = procedure.input.encode(input);
		switch (_g._hx_index) {
			case 0:
				const encoded = _g.data;
				return dispatch(encoded, signal).then(function (raw) {
					const _g = procedure.output.decode(raw);
					switch (_g._hx_index) {
						case 0:
							const output = _g.data;
							return Outcome.Success(output);
							break
						case 1:
							const failure = _g.failure;
							return Outcome.Failure(RpcCallError.InvalidResponse(failure));
							break
					};
				}, function (rejection) {
					return Outcome.Failure(GameCarryRpcClient.classifyRejection(procedure, rejection, signal));
				});
				break
			case 1:
				const failure = _g.failure;
				return Promise.resolve(Outcome.Failure(RpcCallError.InvalidRequest(failure)));
				break
		};
	}
	static classifyRejection(procedure, rejection, signal) {
		if (signal != null && signal.aborted) {
			return RpcCallError.Cancelled(procedure.id);
		};
		const clientError = GameCarryRpcClient.clientError(rejection);
		if (clientError == null) {
			return RpcCallError.Transport(procedure.id);
		};
		const rawData = clientError.data ?? null;
		if (rawData == null) {
			if (GameCarryRpcClient.hasResponse(clientError) || GameCarryRpcClient.hasJsonSyntaxFailure(clientError)) {
				return RpcCallError.Protocol(GameCarryRpcClient.protocolFailure(procedure.id));
			} else {
				return RpcCallError.Transport(procedure.id);
			};
		};
		const _g = GameCarryRpcClient.decodeWireError(rawData, procedure.id);
		switch (_g._hx_index) {
			case 0:
				const _g1 = _g.data;
				const wire = _g1;
				if (wire.code == "CLIENT_CLOSED_REQUEST") {
					return RpcCallError.Cancelled(procedure.id);
				} else {
					const wire = _g1;
					if (wire.application == null) {
						return RpcCallError.Protocol({"procedure": procedure.id, "requestId": wire.requestId, "code": wire.code, "httpStatus": wire.httpStatus});
					} else {
						const wire = _g1;
						const application = wire.application;
						if (application == null || !GameCarryRpcClient.declares(procedure, application.code)) {
							return RpcCallError.Protocol({"procedure": procedure.id, "requestId": wire.requestId, "code": wire.code, "httpStatus": wire.httpStatus});
						} else {
							return RpcCallError.Application({"procedure": procedure.id, "requestId": wire.requestId, "error": application});
						};
					};
				};
				break
			case 1:
				const _g2 = _g.failure;
				return RpcCallError.Protocol(GameCarryRpcClient.protocolFailure(procedure.id));
				break
		};
	}
	static decodeWireError(raw, expectedProcedure) {
		return ExplicitRpcSchema.decode(raw, function (value) {
			const data = RpcSchemaSupport.record(value, "$");
			const code = GameCarryRpcClient.readTrpcCode(data);
			const httpStatus = RpcSchemaSupport.intRange(data, "httpStatus", "$", 100, 599);
			const path = RpcSchemaSupport.boundedString(RpcSchemaSupport.required(data, "path", "$"), "$.path", 128);
			if (path != expectedProcedure) {
				RpcSchemaSupport.reject("field.procedure", "$.path", "Expected the requested procedure path.");
			};
			const extension = RpcSchemaSupport.record(RpcSchemaSupport.required(data, "gamecarry", "$"), "$.gamecarry");
			RpcSchemaSupport.exactString(extension, "formatVersion", "$.gamecarry", "gamecarry.rpc-call-error@1");
			const procedure = RpcSchemaSupport.boundedString(RpcSchemaSupport.required(extension, "procedure", "$.gamecarry"), "$.gamecarry.procedure", 128);
			if (procedure != expectedProcedure) {
				RpcSchemaSupport.reject("field.procedure", "$.gamecarry.procedure", "Expected the requested procedure identifier.");
			};
			let applicationRaw = RpcSchemaSupport.required(extension, "application", "$.gamecarry");
			let application;
			if (((applicationRaw) === null)) {
				application = null;
			} else {
				const _g = RpcApplicationErrorRpcSchema.instance.decode(applicationRaw);
				switch (_g._hx_index) {
					case 0:
						const error = _g.data;
						application = error;
						break
					case 1:
						const failure = _g.failure;
						const issue = failure.issues[0];
						application = RpcSchemaSupport.reject(issue.code, "$.gamecarry.application" + HxOverrides.substr(issue.path, 1, null), issue.message);
						break
				};
			};
			return {"code": code, "httpStatus": httpStatus, "requestId": RpcSchemaSupport.nullableString(extension, "requestId", "$.gamecarry", 128), "application": application};
		});
	}
	static readTrpcCode(data) {
		const value = RpcSchemaSupport.boundedString(RpcSchemaSupport.required(data, "code", "$"), "$.code", 32);
		switch (value) {
			case "BAD_GATEWAY":
				return "BAD_GATEWAY";
				break
			case "BAD_REQUEST":
				return "BAD_REQUEST";
				break
			case "CLIENT_CLOSED_REQUEST":
				return "CLIENT_CLOSED_REQUEST";
				break
			case "CONFLICT":
				return "CONFLICT";
				break
			case "FORBIDDEN":
				return "FORBIDDEN";
				break
			case "GATEWAY_TIMEOUT":
				return "GATEWAY_TIMEOUT";
				break
			case "INTERNAL_SERVER_ERROR":
				return "INTERNAL_SERVER_ERROR";
				break
			case "METHOD_NOT_SUPPORTED":
				return "METHOD_NOT_SUPPORTED";
				break
			case "NOT_FOUND":
				return "NOT_FOUND";
				break
			case "NOT_IMPLEMENTED":
				return "NOT_IMPLEMENTED";
				break
			case "PARSE_ERROR":
				return "PARSE_ERROR";
				break
			case "PAYLOAD_TOO_LARGE":
				return "PAYLOAD_TOO_LARGE";
				break
			case "PAYMENT_REQUIRED":
				return "PAYMENT_REQUIRED";
				break
			case "PRECONDITION_FAILED":
				return "PRECONDITION_FAILED";
				break
			case "SERVICE_UNAVAILABLE":
				return "SERVICE_UNAVAILABLE";
				break
			case "TIMEOUT":
				return "TIMEOUT";
				break
			case "TOO_MANY_REQUESTS":
				return "TOO_MANY_REQUESTS";
				break
			case "UNAUTHORIZED":
				return "UNAUTHORIZED";
				break
			case "UNPROCESSABLE_CONTENT":
				return "UNPROCESSABLE_CONTENT";
				break
			case "UNSUPPORTED_MEDIA_TYPE":
				return "UNSUPPORTED_MEDIA_TYPE";
				break
			default:
			return RpcSchemaSupport.reject("field.trpc-code", "$.code", "Expected a declared tRPC error code.");
		};
	}
	static declares(procedure, code) {
		switch (procedure.businessErrorSet) {
			case "catalog":
				return code == "CATALOG_UNAVAILABLE";
				break
			case "deleteArchive":
				if (!(code == "ARCHIVE_ACCESS_DENIED" || code == "ARCHIVE_NOT_FOUND" || code == "ARCHIVE_DIGEST_CONFLICT" || code == "ARCHIVE_IDEMPOTENCY_CONFLICT")) {
					return code == "ARCHIVE_DELETE_FAILED";
				} else {
					return true;
				};
				break
		};
	}
	static hasResponse(error) {
		const meta = error.meta ?? null;
		if (meta == null) {
			return false;
		};
		const record = SafeRpcRecord.fromUnknown(meta);
		if (record == null) {
			return false;
		};
		const _g = SafeRpcRecord.read(record, "response");
		switch (_g._hx_index) {
			case 0:case 1:
				return false;
				break
			case 2:
				const _g1 = _g.value;
				return true;
				break
		};
	}
	static hasJsonSyntaxFailure(error) {
		const cause = error.cause ?? null;
		if (cause != null) {
			return ((cause) instanceof SyntaxError);
		} else {
			return false;
		};
	}
	static protocolFailure(procedure) {
		return {"procedure": procedure, "requestId": null, "code": null, "httpStatus": null};
	}

	/**
	 * Narrows one unknown rejection to the official product client error.
	 */
	static clientError(value) {
		return (value) instanceof TRPCClientError ? (value) : null;
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.client.GameCarryRpcClient"
	}
	get __class__() {
		return GameCarryRpcClient
	}
}
GameCarryRpcClient.prototype.client = null;

//# sourceMappingURL=GameCarryRpcClient.js.map
