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
import type {RpcValidationFailure} from "../RpcValidationFailure.js"
import type {RpcProtocolFailure, RpcApplicationFailure} from "./RpcCallError.js"
import type {GameCarryRpcContext, GameCarryRpcErrorShape, GameCarryRouterRecord, GameCarryProcedureDef, GameCarryAuthorizedRpcContext} from "../server/GameCarryRpcTypes.js"
import type {CatalogInput} from "../../../contracts/cloud/CatalogInput.js"
import type {CatalogPage} from "../../../contracts/cloud/CatalogPage.js"
import type {DeleteArchiveInput} from "../../../contracts/cloud/DeleteArchiveInput.js"
import type {DeleteArchiveReceipt} from "../../../contracts/cloud/DeleteArchiveReceipt.js"
import type {RpcApplicationError} from "../../../contracts/cloud/RpcApplicationError.js"
import type {RpcErrorDetail} from "../../../contracts/cloud/RpcErrorDetail.js"
import type {RpcIssue} from "../../../contracts/cloud/RpcIssue.js"
import type {RpcPropertyRead} from "../schema/SafeRpcRecord.js"

/**
 * Typed Haxe facade over tRPC's official untyped client and `httpLink`.
 *
 * Input is encoded before dispatch. Successful output and public application
 * failures are decoded before trusted application code can observe them.
 */
export class GameCarryRpcClient extends Register.inherits() {
	constructor(client: ReturnType<typeof import('@trpc/client').createTRPCUntypedClient<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryRouterRecord>>>) {
		super(client);
	}
	declare client: ReturnType<typeof import('@trpc/client').createTRPCUntypedClient<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryRouterRecord>>>;
	[Register.new](...args: never[]): void;
	[Register.new](client: ReturnType<typeof import('@trpc/client').createTRPCUntypedClient<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryRouterRecord>>>): void {
		this.client = client;
	}
	catalog(input: CatalogInput, signal: globalThis.AbortSignal | null = null): globalThis.Promise<Outcome<CatalogPage, RpcCallError>> {
		const procedure: GameCarryProcedureDef<CatalogInput, CatalogPage, GameCarryAuthorizedRpcContext> = GameCarryProcedureCatalog.catalog();
		const _gthis: GameCarryRpcClient = this;
		return GameCarryRpcClient.execute(procedure, input, signal, function (encoded: unknown, activeSignal: globalThis.AbortSignal | null) {
			if (activeSignal == null) {
				return _gthis.client.query(procedure.id, encoded);
			} else {
				return _gthis.client.query(procedure.id, encoded, {"signal": (activeSignal ?? undefined)});
			};
		});
	}
	deleteArchive(input: DeleteArchiveInput, signal: globalThis.AbortSignal | null = null): globalThis.Promise<Outcome<DeleteArchiveReceipt, RpcCallError>> {
		const procedure: GameCarryProcedureDef<DeleteArchiveInput, DeleteArchiveReceipt, GameCarryAuthorizedRpcContext> = GameCarryProcedureCatalog.deleteArchive();
		const _gthis: GameCarryRpcClient = this;
		return GameCarryRpcClient.execute(procedure, input, signal, function (encoded: unknown, activeSignal: globalThis.AbortSignal | null) {
			if (activeSignal == null) {
				return _gthis.client.mutation(procedure.id, encoded);
			} else {
				return _gthis.client.mutation(procedure.id, encoded, {"signal": (activeSignal ?? undefined)});
			};
		});
	}
	static connect(url: string): GameCarryRpcClient {
		const link: ReturnType<typeof import('@trpc/client').httpLink<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryRouterRecord>>> = httpLink<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryRouterRecord>>({"url": url});
		return new GameCarryRpcClient(createTRPCUntypedClient<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryRouterRecord>>({"links": [link]}));
	}
	static execute<Input, Output, HandlerContext>(procedure: GameCarryProcedureDef<Input, Output, HandlerContext>, input: Input, signal: globalThis.AbortSignal | null, dispatch: ((arg0: unknown, arg1: globalThis.AbortSignal | null) => globalThis.Promise<unknown>)): globalThis.Promise<Outcome<Output, RpcCallError>> {
		const _g: Outcome<unknown, RpcValidationFailure> = procedure.input.encode(input);
		switch (_g._hx_index) {
			case 0: {
				const encoded: unknown = _g.data;
				return dispatch(encoded, signal).then(function (raw: unknown) {
					const _g_1: Outcome<Output, RpcValidationFailure> = procedure.output.decode(raw);
					switch (_g_1._hx_index) {
						case 0: {
							const output: Output = _g_1.data;
							return Outcome.Success<Output, RpcCallError>(output);
							break;
						}
						case 1: {
							const failure: RpcValidationFailure = _g_1.failure;
							return Outcome.Failure<Output, RpcCallError>(RpcCallError.InvalidResponse(failure));
							break;
						}
						default: {
							throw "unreachable";
						}
					};
				}, function (rejection: unknown) {
					return Outcome.Failure<Output, RpcCallError>(GameCarryRpcClient.classifyRejection(procedure, rejection, signal));
				});
				break;
			}
			case 1: {
				const failure: RpcValidationFailure = _g.failure;
				return globalThis.Promise.resolve(Outcome.Failure<Output, RpcCallError>(RpcCallError.InvalidRequest(failure)));
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static classifyRejection<Input, Output, HandlerContext>(procedure: GameCarryProcedureDef<Input, Output, HandlerContext>, rejection: unknown, signal: globalThis.AbortSignal | null): RpcCallError {
		if (signal != null && signal.aborted) {
			return RpcCallError.Cancelled(procedure.id);
		};
		const clientError: import('@trpc/client').TRPCClientError<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryRouterRecord>> | null = GameCarryRpcClient.clientError(rejection);
		if (clientError == null) {
			return RpcCallError.Transport(procedure.id);
		};
		const rawData: unknown | null = clientError.data ?? null;
		if (rawData == null) {
			if (GameCarryRpcClient.hasResponse(clientError) || GameCarryRpcClient.hasJsonSyntaxFailure(clientError)) {
				return RpcCallError.Protocol(GameCarryRpcClient.protocolFailure(procedure.id));
			} else {
				return RpcCallError.Transport(procedure.id);
			};
		};
		const _g_2: Outcome<{
			application: RpcApplicationError | null,
			code: import('@trpc/server').TRPC_ERROR_CODE_KEY,
			httpStatus: number,
			requestId: string | null
		}, RpcValidationFailure> = GameCarryRpcClient.decodeWireError(rawData, procedure.id);
		switch (_g_2._hx_index) {
			case 0: {
				const _g1: {
					application: RpcApplicationError | null,
					code: import('@trpc/server').TRPC_ERROR_CODE_KEY,
					httpStatus: number,
					requestId: string | null
				} = _g_2.data;
				const wire: {
					application: RpcApplicationError | null,
					code: import('@trpc/server').TRPC_ERROR_CODE_KEY,
					httpStatus: number,
					requestId: string | null
				} = _g1;
				if (wire.code == Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("CLIENT_CLOSED_REQUEST")) {
					return RpcCallError.Cancelled(procedure.id);
				} else {
					const wire_1: {
						application: RpcApplicationError | null,
						code: import('@trpc/server').TRPC_ERROR_CODE_KEY,
						httpStatus: number,
						requestId: string | null
					} = _g1;
					if (wire_1.application == null) {
						return RpcCallError.Protocol({"procedure": procedure.id, "requestId": wire_1.requestId, "code": wire_1.code, "httpStatus": wire_1.httpStatus});
					} else {
						const wire_2: {
							application: RpcApplicationError | null,
							code: import('@trpc/server').TRPC_ERROR_CODE_KEY,
							httpStatus: number,
							requestId: string | null
						} = _g1;
						const application: RpcApplicationError | null = wire_2.application;
						if (application == null || !GameCarryRpcClient.declares(procedure, application.code)) {
							return RpcCallError.Protocol({"procedure": procedure.id, "requestId": wire_2.requestId, "code": wire_2.code, "httpStatus": wire_2.httpStatus});
						} else {
							return RpcCallError.Application({"procedure": procedure.id, "requestId": wire_2.requestId, "error": application});
						};
					};
				};
				break;
			}
			case 1: {
				const _g2: RpcValidationFailure = _g_2.failure;
				return RpcCallError.Protocol(GameCarryRpcClient.protocolFailure(procedure.id));
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static decodeWireError(raw: unknown, expectedProcedure: "archive.catalog" | "archive.delete"): Outcome<{
		application: RpcApplicationError | null,
		code: import('@trpc/server').TRPC_ERROR_CODE_KEY,
		httpStatus: number,
		requestId: string | null
	}, RpcValidationFailure> {
		return ExplicitRpcSchema.decode(raw, function (value: unknown) {
			const data: Readonly<Record<string, unknown>> = RpcSchemaSupport.record(value, "$");
			const code: import('@trpc/server').TRPC_ERROR_CODE_KEY = GameCarryRpcClient.readTrpcCode(data);
			const httpStatus: number = RpcSchemaSupport.intRange(data, "httpStatus", "$", 100, 599);
			const path: string = RpcSchemaSupport.boundedString(RpcSchemaSupport.required(data, "path", "$"), "$.path", 128);
			if (path != expectedProcedure) {
				RpcSchemaSupport.reject("field.procedure", "$.path", "Expected the requested procedure path.");
			};
			const extension: Readonly<Record<string, unknown>> = RpcSchemaSupport.record(RpcSchemaSupport.required(data, "gamecarry", "$"), "$.gamecarry");
			RpcSchemaSupport.exactString(extension, "formatVersion", "$.gamecarry", "gamecarry.rpc-call-error@1");
			const procedure: string = RpcSchemaSupport.boundedString(RpcSchemaSupport.required(extension, "procedure", "$.gamecarry"), "$.gamecarry.procedure", 128);
			if (procedure != expectedProcedure) {
				RpcSchemaSupport.reject("field.procedure", "$.gamecarry.procedure", "Expected the requested procedure identifier.");
			};
			let applicationRaw: unknown = RpcSchemaSupport.required(extension, "application", "$.gamecarry");
			let application: {
				code: "ARCHIVE_ACCESS_DENIED" | "ARCHIVE_DELETE_FAILED" | "ARCHIVE_DIGEST_CONFLICT" | "ARCHIVE_IDEMPOTENCY_CONFLICT" | "ARCHIVE_NOT_FOUND" | "AUTH_REQUIRED" | "CATALOG_UNAVAILABLE" | "INTERNAL" | "INVALID_INPUT",
				details: RpcErrorDetail[],
				formatVersion: 'gamecarry.rpc-error@1',
				issues: RpcIssue[],
				message: string,
				retry: "backoff" | "immediate" | "never" | "userAction"
			} | null;
			if (((applicationRaw) === null)) {
				application = null;
			} else {
				const _g_3: Outcome<RpcApplicationError, RpcValidationFailure> = RpcApplicationErrorRpcSchema.instance.decode(applicationRaw);
				switch (_g_3._hx_index) {
					case 0: {
						const error: RpcApplicationError = _g_3.data;
						application = error;
						break;
					}
					case 1: {
						const failure: RpcValidationFailure = _g_3.failure;
						const issue: RpcIssue = failure.issues[0]!;
						application = RpcSchemaSupport.reject(issue.code, "$.gamecarry.application" + HxOverrides.substr(issue.path, 1, null), issue.message);
						break;
					}
				};
			};
			return {"code": code, "httpStatus": httpStatus, "requestId": RpcSchemaSupport.nullableString(extension, "requestId", "$.gamecarry", 128), "application": application};
		});
	}
	static readTrpcCode(data: Readonly<Record<string, unknown>>): import('@trpc/server').TRPC_ERROR_CODE_KEY {
		const value: string = RpcSchemaSupport.boundedString(RpcSchemaSupport.required(data, "code", "$"), "$.code", 32);
		switch (value) {
			case "BAD_GATEWAY": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("BAD_GATEWAY");
				break;
			}
			case "BAD_REQUEST": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("BAD_REQUEST");
				break;
			}
			case "CLIENT_CLOSED_REQUEST": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("CLIENT_CLOSED_REQUEST");
				break;
			}
			case "CONFLICT": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("CONFLICT");
				break;
			}
			case "FORBIDDEN": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("FORBIDDEN");
				break;
			}
			case "GATEWAY_TIMEOUT": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("GATEWAY_TIMEOUT");
				break;
			}
			case "INTERNAL_SERVER_ERROR": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("INTERNAL_SERVER_ERROR");
				break;
			}
			case "METHOD_NOT_SUPPORTED": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("METHOD_NOT_SUPPORTED");
				break;
			}
			case "NOT_FOUND": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("NOT_FOUND");
				break;
			}
			case "NOT_IMPLEMENTED": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("NOT_IMPLEMENTED");
				break;
			}
			case "PARSE_ERROR": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("PARSE_ERROR");
				break;
			}
			case "PAYLOAD_TOO_LARGE": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("PAYLOAD_TOO_LARGE");
				break;
			}
			case "PAYMENT_REQUIRED": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("PAYMENT_REQUIRED");
				break;
			}
			case "PRECONDITION_FAILED": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("PRECONDITION_FAILED");
				break;
			}
			case "SERVICE_UNAVAILABLE": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("SERVICE_UNAVAILABLE");
				break;
			}
			case "TIMEOUT": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("TIMEOUT");
				break;
			}
			case "TOO_MANY_REQUESTS": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("TOO_MANY_REQUESTS");
				break;
			}
			case "UNAUTHORIZED": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("UNAUTHORIZED");
				break;
			}
			case "UNPROCESSABLE_CONTENT": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("UNPROCESSABLE_CONTENT");
				break;
			}
			case "UNSUPPORTED_MEDIA_TYPE": {
				return Register.unsafeCast<import('@trpc/server').TRPC_ERROR_CODE_KEY>("UNSUPPORTED_MEDIA_TYPE");
				break;
			}
			default: {
				return RpcSchemaSupport.reject("field.trpc-code", "$.code", "Expected a declared tRPC error code.");
			}
		};
	}
	static declares<Input, Output, HandlerContext>(procedure: GameCarryProcedureDef<Input, Output, HandlerContext>, code: "ARCHIVE_ACCESS_DENIED" | "ARCHIVE_DELETE_FAILED" | "ARCHIVE_DIGEST_CONFLICT" | "ARCHIVE_IDEMPOTENCY_CONFLICT" | "ARCHIVE_NOT_FOUND" | "AUTH_REQUIRED" | "CATALOG_UNAVAILABLE" | "INTERNAL" | "INVALID_INPUT"): boolean {
		switch (procedure.businessErrorSet) {
			case "catalog": {
				return code == "CATALOG_UNAVAILABLE";
				break;
			}
			case "deleteArchive": {
				if (!(code == "ARCHIVE_ACCESS_DENIED" || code == "ARCHIVE_NOT_FOUND" || code == "ARCHIVE_DIGEST_CONFLICT" || code == "ARCHIVE_IDEMPOTENCY_CONFLICT")) {
					return code == "ARCHIVE_DELETE_FAILED";
				} else {
					return true;
				};
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static hasResponse(error: import('@trpc/client').TRPCClientError<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryRouterRecord>>): boolean {
		const meta: unknown | null = error.meta ?? null;
		if (meta == null) {
			return false;
		};
		const record: Readonly<Record<string, unknown>> | null = SafeRpcRecord.fromUnknown(meta);
		if (record == null) {
			return false;
		};
		const _g_4: RpcPropertyRead = SafeRpcRecord.read(record, "response");
		switch (_g_4._hx_index) {
			case 0:case 1: {
				return false;
				break;
			}
			case 2: {
				const _g1_1: unknown = _g_4.value;
				return true;
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static hasJsonSyntaxFailure(error: import('@trpc/client').TRPCClientError<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryRouterRecord>>): boolean {
		const cause: globalThis.Error | null = error.cause ?? null;
		if (cause != null) {
			return ((cause) instanceof SyntaxError);
		} else {
			return false;
		};
	}
	static protocolFailure(procedure: "archive.catalog" | "archive.delete"): RpcProtocolFailure {
		return {"procedure": procedure, "requestId": null, "code": null, "httpStatus": null};
	}

	/**
	 * Narrows one unknown rejection to the official product client error.
	 */
	static clientError(value: unknown): import('@trpc/client').TRPCClientError<import('@trpc/server').TRPCBuiltRouter<{ readonly ctx: GameCarryRpcContext; readonly meta: object; readonly errorShape: GameCarryRpcErrorShape; readonly transformer: false }, GameCarryRouterRecord>> | null {
		return (value) instanceof TRPCClientError ? (value) : null;
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.client.GameCarryRpcClient"
	}
	get __class__(): Function {
		return GameCarryRpcClient
	}
}
Register.setHxClass("gamecarry.cloud.rpc.client.GameCarryRpcClient", GameCarryRpcClient);

Register.seedProtoField(GameCarryRpcClient, "client");

//# sourceMappingURL=GameCarryRpcClient.ts.map
