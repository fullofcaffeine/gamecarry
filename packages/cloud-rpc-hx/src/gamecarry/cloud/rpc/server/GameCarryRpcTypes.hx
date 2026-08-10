package gamecarry.cloud.rpc.server;

import gamecarry.auth.AuthenticationState;
import gamecarry.cloud.rpc.RpcSchema;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcBuiltRouter;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcMutationProcedure;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcQueryProcedure;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcRootTypes;
import gamecarry.cloud.rpc.trpc.TrpcWeb.TrpcAbortSignal;
import gamecarry.contracts.cloud.CatalogInput;
import gamecarry.contracts.cloud.CatalogPage;
import gamecarry.contracts.cloud.DeleteArchiveInput;
import gamecarry.contracts.cloud.DeleteArchiveReceipt;
import gamecarry.contracts.cloud.RpcApplicationError;
import genes.ts.Undefinable;
import js.lib.Promise;
import tink.core.Outcome;

/** Stable identifiers for the two product procedures admitted by this proof. */
enum abstract GameCarryProcedureId(String) to String {
  final ArchiveCatalog = "archive.catalog";
  final ArchiveDelete = "archive.delete";
}

enum abstract GameCarryProcedureKind(String) to String {
  final Query = "query";
  final Mutation = "mutation";
}

enum abstract GameCarryRpcAccess(String) to String {
  final Authenticated = "authenticated";
}

/** Closed error sets prevent runtime mutation of an allowlist array. */
enum abstract GameCarryBusinessErrorSet(String) to String {
  final Catalog = "catalog";
  final DeleteArchive = "deleteArchive";
}

/**
 * Haxe-owned description shared by server construction and the later client.
 *
 * It contains no transport callback or native tRPC value. The schema and
 * error set are the complete runtime contract for one product procedure.
 */
typedef GameCarryProcedureDef<Input, Output> = {
  final id:GameCarryProcedureId;
  final kind:GameCarryProcedureKind;
  final input:RpcSchema<Input>;
  final output:RpcSchema<Output>;
  final access:GameCarryRpcAccess;
  final businessErrorSet:GameCarryBusinessErrorSet;
}

typedef GameCarryRpcContext = {
  final requestId:String;
  final authentication:AuthenticationState<String>;
}

/** Context visible only after authentication middleware succeeds. */
typedef GameCarryAuthenticatedRpcContext = {
  final requestId:String;
  final principalId:String;
}

typedef GameCarryHandlerOptions<Input> = {
  final ctx:GameCarryAuthenticatedRpcContext;
  final input:Input;
  final signal:Undefinable<TrpcAbortSignal>;
}

typedef GameCarryAsyncHandler<Input, Output> =
  GameCarryHandlerOptions<Input>->Promise<Outcome<Output, RpcApplicationError>>;

typedef GameCarryRpcHandlers = {
  final catalog:GameCarryAsyncHandler<CatalogInput, CatalogPage>;
  final deleteArchive:GameCarryAsyncHandler<DeleteArchiveInput, DeleteArchiveReceipt>;
}

enum abstract GameCarryRpcFailurePhase(String) to String {
  final HandlerRejected = "handlerRejected";
  final UndeclaredApplicationError = "undeclaredApplicationError";
}

/** Redacted diagnostic facts. It cannot carry native error text or input. */
typedef GameCarryRpcFailureReport = {
  final procedure:GameCarryProcedureId;
  final requestId:String;
  final phase:GameCarryRpcFailurePhase;
}

typedef GameCarryRpcFailureReporter = GameCarryRpcFailureReport->Void;

typedef GameCarryRpcRuntimeOptions = {
  final reportFailure:GameCarryRpcFailureReporter;
}

typedef GameCarryArchiveProcedureRecord = {
  final catalog:TrpcQueryProcedure<CatalogInput, CatalogPage>;
  final delete:TrpcMutationProcedure<DeleteArchiveInput, DeleteArchiveReceipt>;
}

typedef GameCarryArchiveRouter =
  TrpcBuiltRouter<TrpcRootTypes<GameCarryRpcContext>, GameCarryArchiveProcedureRecord>;

typedef GameCarryRouterRecord = {
  final archive:GameCarryArchiveProcedureRecord;
}

typedef GameCarryAppRouter =
  TrpcBuiltRouter<TrpcRootTypes<GameCarryRpcContext>, GameCarryRouterRecord>;
