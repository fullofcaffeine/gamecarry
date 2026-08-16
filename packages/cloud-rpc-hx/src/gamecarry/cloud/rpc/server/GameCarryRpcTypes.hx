package gamecarry.cloud.rpc.server;

import gamecarry.auth.AuthenticationState;
import gamecarry.auth.PermissionPolicy;
import gamecarry.auth.Principal;
import gamecarry.auth.gamecarry.GameCarryPermission;
import gamecarry.cloud.rpc.RpcSchema;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcBuiltRouter;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcErrorCode;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcErrorCodeNumber;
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

@:ts.type("'gamecarry.rpc-call-error@1'")
enum abstract GameCarryRpcErrorFormatVersion(String) to String {
  final V1 = "gamecarry.rpc-call-error@1";
}

/** Safe product facts added to every tRPC error response. */
typedef GameCarryRpcErrorExtension = {
  final formatVersion:GameCarryRpcErrorFormatVersion;
  final requestId:Null<String>;
  final procedure:Null<GameCarryProcedureId>;
  final application:Null<RpcApplicationError>;
}

/** tRPC's public error data with one bounded GameCarry extension. */
typedef GameCarryRpcErrorData = {
  final code:TrpcErrorCode;
  final httpStatus:Int;
  final path:Undefinable<String>;
  final gamecarry:GameCarryRpcErrorExtension;
}

/** Exact error shape inferred by the official native tRPC client. */
typedef GameCarryRpcErrorShape = {
  final message:String;
  final code:TrpcErrorCodeNumber;
  final data:GameCarryRpcErrorData;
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
typedef GameCarryPublicRpcContext = {
  final requestId:String;
}

/** Context visible only after authentication middleware succeeds. */
typedef GameCarryAuthenticatedRpcContext = {
  final requestId:String;
  final principal:Principal<String>;
}

/** Context visible only after one exact operation permission is allowed. */
typedef GameCarryAuthorizedRpcContext = {
  final requestId:String;
  final principal:Principal<String>;
  final permission:GameCarryPermission;
}

/** Closed runtime rules behind the typed access declaration. */
enum GameCarryRpcAccessRule {
  Public;
  Authenticated;
  Requires(permission:GameCarryPermission);
}

/**
 * Statically relates one access rule to the context its handler receives.
 *
 * The private constructor prevents ordinary Haxe code from pairing a public
 * rule with an authenticated or permission-authorized handler context.
 */
abstract GameCarryRpcAccess<Context>(GameCarryRpcAccessRule) {
  private inline function new(rule:GameCarryRpcAccessRule)
    this = rule;

  @:keep
  public static function publicProcedure():GameCarryRpcAccess<GameCarryPublicRpcContext>
    return new GameCarryRpcAccess(Public);

  @:keep
  public static function authenticatedProcedure():GameCarryRpcAccess<GameCarryAuthenticatedRpcContext>
    return new GameCarryRpcAccess(Authenticated);

  public static function requires(
    permission:GameCarryPermission
  ):GameCarryRpcAccess<GameCarryAuthorizedRpcContext>
    return new GameCarryRpcAccess(Requires(permission));

  public inline function rule():GameCarryRpcAccessRule
    return this;
}

typedef GameCarryProcedureDef<Input, Output, HandlerContext> = {
  final id:GameCarryProcedureId;
  final kind:GameCarryProcedureKind;
  final input:RpcSchema<Input>;
  final output:RpcSchema<Output>;
  final access:GameCarryRpcAccess<HandlerContext>;
  final businessErrorSet:GameCarryBusinessErrorSet;
}

typedef GameCarryRpcContext = {
  final requestId:String;
  final authentication:AuthenticationState<String>;
}

typedef GameCarryHandlerOptions<Input, HandlerContext> = {
  final ctx:HandlerContext;
  final input:Input;
  final signal:Undefinable<TrpcAbortSignal>;
}

typedef GameCarryAsyncHandler<Input, Output, HandlerContext> =
  GameCarryHandlerOptions<Input, HandlerContext>->Promise<Outcome<Output, RpcApplicationError>>;

typedef GameCarryRpcHandlers = {
  final catalog:GameCarryAsyncHandler<CatalogInput, CatalogPage, GameCarryAuthorizedRpcContext>;
  final deleteArchive:GameCarryAsyncHandler<DeleteArchiveInput, DeleteArchiveReceipt, GameCarryAuthorizedRpcContext>;
}

enum abstract GameCarryRpcFailurePhase(String) to String {
  final HandlerRejected = "handlerRejected";
  final UndeclaredApplicationError = "undeclaredApplicationError";
  final AuthorizationPolicyFailed = "authorizationPolicyFailed";
}

/** Redacted diagnostic facts. It cannot carry native error text or input. */
typedef GameCarryRpcFailureReport = {
  final procedure:GameCarryProcedureId;
  final requestId:String;
  final phase:GameCarryRpcFailurePhase;
}

typedef GameCarryRpcFailureReporter = GameCarryRpcFailureReport->Void;

typedef GameCarryRpcRuntimeOptions = {
  final permissionPolicy:PermissionPolicy<String, GameCarryPermission>;
  final reportFailure:GameCarryRpcFailureReporter;
}

typedef GameCarryArchiveProcedureRecord = {
  final catalog:TrpcQueryProcedure<CatalogInput, CatalogPage>;
  final delete:TrpcMutationProcedure<DeleteArchiveInput, DeleteArchiveReceipt>;
}

typedef GameCarryArchiveRouter =
  TrpcBuiltRouter<TrpcRootTypes<GameCarryRpcContext, GameCarryRpcErrorShape>, GameCarryArchiveProcedureRecord>;

typedef GameCarryRouterRecord = {
  final archive:GameCarryArchiveProcedureRecord;
}

typedef GameCarryAppRouter =
  TrpcBuiltRouter<TrpcRootTypes<GameCarryRpcContext, GameCarryRpcErrorShape>, GameCarryRouterRecord>;
