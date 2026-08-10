package gamecarry.cloud.rpc.server;

import gamecarry.auth.AuthenticationState;
import gamecarry.auth.AuthorizationDecision;
import gamecarry.auth.AuthorizationDenial;
import gamecarry.auth.PermissionPolicy;
import gamecarry.auth.gamecarry.GameCarryPermission;
import gamecarry.cloud.rpc.RpcSchema;
import gamecarry.cloud.rpc.schema.RpcApplicationErrorRpcSchema;
import gamecarry.cloud.rpc.schema.SafeRpcRecord;
import gamecarry.cloud.rpc.schema.SafeRpcRecord.RpcPropertyRead;
import gamecarry.cloud.rpc.server.GameCarryProcedureCatalog;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryAppRouter;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryArchiveRouter;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryAsyncHandler;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryAuthenticatedRpcContext;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryAuthorizedRpcContext;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryProcedureDef;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryProcedureId;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcErrorExtension;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcErrorFormatVersion;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcErrorShape;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcAccess;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcAccessRule;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcContext;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcFailurePhase;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcFailureReporter;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcHandlers;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcRuntimeOptions;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryPublicRpcContext;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcContextBuilder;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcError;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcErrorCode;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcErrorFormatterOptions;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcMiddlewareBuilder;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcRoot;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcParser;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcServerBindings;
import gamecarry.cloud.rpc.trpc.TrpcWeb.TrpcAbortSignal;
import gamecarry.contracts.cloud.CatalogInput;
import gamecarry.contracts.cloud.CatalogPage;
import gamecarry.contracts.cloud.DeleteArchiveInput;
import gamecarry.contracts.cloud.DeleteArchiveReceipt;
import gamecarry.contracts.cloud.RpcApplicationError;
import gamecarry.contracts.cloud.RpcErrorCode;
import gamecarry.contracts.cloud.RpcErrorFormatVersion;
import gamecarry.contracts.cloud.RpcRetry;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import genes.ts.Undefinable;
import js.lib.Promise;
import tink.core.Outcome;

/**
 * Creates the real two-procedure GameCarry router from typed application
 * handlers. Haxe owns contracts and policy; tRPC owns transport execution.
 */
@:expose("createGameCarryRouter")
@:genes.moduleFunction("createGameCarryRouter")
function createGameCarryRouter(
  handlers:GameCarryRpcHandlers,
  options:GameCarryRpcRuntimeOptions
):GameCarryAppRouter {
  final contextBuilder:TrpcContextBuilder<GameCarryRpcContext> =
    TrpcServerBindings.context();
  final t = contextBuilder.create({
    errorFormatter: formatterOptions ->
      GameCarryRouterRuntime.formatError(formatterOptions)
  });

  final catalog = GameCarryProcedureCatalog.catalog();
  final deleteArchive = GameCarryProcedureCatalog.deleteArchive();
  final reportFailure = options.reportFailure;
  final catalogAccess = GameCarryAccessMiddleware.requires(
    t,
    catalog.id,
    catalog.access,
    options.permissionPolicy,
    reportFailure
  );
  final deleteAccess = GameCarryAccessMiddleware.requires(
    t,
    deleteArchive.id,
    deleteArchive.access,
    options.permissionPolicy,
    reportFailure
  );
  final archive:GameCarryArchiveRouter = t.router({
    catalog: t.procedure
      .use(catalogAccess)
      .input(GameCarryRouterRuntime.inputParser(catalog.input))
      .output(GameCarryRouterRuntime.outputParser(catalog.output))
      .query(options -> GameCarryRouterRuntime.invoke(
        catalog,
        handlers.catalog,
        {ctx: options.ctx, input: options.input, signal: options.signal},
        options.ctx.requestId,
        reportFailure
      )),
    delete: t.procedure
      .use(deleteAccess)
      .input(GameCarryRouterRuntime.inputParser(deleteArchive.input))
      .output(GameCarryRouterRuntime.outputParser(deleteArchive.output))
      .mutation(options -> GameCarryRouterRuntime.invoke(
        deleteArchive,
        handlers.deleteArchive,
        {ctx: options.ctx, input: options.input, signal: options.signal},
        options.ctx.requestId,
        reportFailure
      ))
  });

  return t.router({archive: archive});
}

/** Builds the three access forms without changing product resource policy. */
@:keep
final class GameCarryAccessMiddleware {
  public static function publicProcedure<ErrorShape>(
    t:TrpcRoot<GameCarryRpcContext, ErrorShape>,
    access:GameCarryRpcAccess<GameCarryPublicRpcContext>
  ):TrpcMiddlewareBuilder<GameCarryRpcContext, GameCarryPublicRpcContext> {
    switch access.rule() {
      case Public:
      case Authenticated | Requires(_):
        throw GameCarryRouterRuntime.internalError();
    }

    return t.middleware(options -> {
      if (GameCarryRouterRuntime.isAborted(options.signal))
        throw GameCarryRouterRuntime.cancelledError();
      return options.next.invoke({ctx: {requestId: options.ctx.requestId}});
    });
  }

  public static function authenticatedProcedure<ErrorShape>(
    t:TrpcRoot<GameCarryRpcContext, ErrorShape>,
    access:GameCarryRpcAccess<GameCarryAuthenticatedRpcContext>
  ):TrpcMiddlewareBuilder<GameCarryRpcContext, GameCarryAuthenticatedRpcContext> {
    switch access.rule() {
      case Authenticated:
      case Public | Requires(_):
        throw GameCarryRouterRuntime.internalError();
    }

    return t.middleware(options -> {
      if (GameCarryRouterRuntime.isAborted(options.signal))
        throw GameCarryRouterRuntime.cancelledError();
      final principal = requirePrincipal(options.ctx.authentication);
      return options.next.invoke({
        ctx: {requestId: options.ctx.requestId, principal: principal}
      });
    });
  }

  public static function requires<ErrorShape>(
    t:TrpcRoot<GameCarryRpcContext, ErrorShape>,
    procedure:GameCarryProcedureId,
    access:GameCarryRpcAccess<GameCarryAuthorizedRpcContext>,
    policy:PermissionPolicy<String, GameCarryPermission>,
    reportFailure:GameCarryRpcFailureReporter
  ):TrpcMiddlewareBuilder<GameCarryRpcContext, GameCarryAuthorizedRpcContext> {
    final permission = switch access.rule() {
      case Requires(value): value;
      case Public | Authenticated:
        throw GameCarryRouterRuntime.internalError();
    };

    return t.middleware(options -> {
      if (GameCarryRouterRuntime.isAborted(options.signal))
        throw GameCarryRouterRuntime.cancelledError();

      final principal = requirePrincipal(options.ctx.authentication);

      final decision = try {
        policy.decide(principal, permission);
      } catch (_:Dynamic) {
        // Policy is trusted Haxe code, but JavaScript can still throw any
        // value. Never expose that value through the public RPC failure.
        GameCarryRouterRuntime.reportSafely(reportFailure, {
          procedure: procedure,
          requestId: options.ctx.requestId,
          phase: GameCarryRpcFailurePhase.AuthorizationPolicyFailed
        });
        throw GameCarryRouterRuntime.internalError();
      };

      switch decision {
        case Allowed:
        case Denied(reason): throw authorizationError(reason);
      }

      if (GameCarryRouterRuntime.isAborted(options.signal))
        throw GameCarryRouterRuntime.cancelledError();

      final context:GameCarryAuthorizedRpcContext = {
        requestId: options.ctx.requestId,
        principal: principal,
        permission: permission
      };
      return options.next.invoke({ctx: context});
    });
  }

  static function requirePrincipal(
    authentication:AuthenticationState<String>
  ):gamecarry.auth.Principal<String> {
    return switch authentication {
      case Anonymous: throw authorizationError(AuthenticationRequired);
      case Authenticated(value): value;
    };
  }

  static function authorizationError(reason:AuthorizationDenial):TrpcError {
    return switch reason {
      case AuthenticationRequired:
        new TrpcError({
          code: TrpcErrorCode.Unauthorized,
          message: "Authentication is required."
        });
      case PermissionRequired:
        new TrpcError({
          code: TrpcErrorCode.Forbidden,
          message: "Permission is required."
        });
      case FreshAuthenticationRequired:
        new TrpcError({
          code: TrpcErrorCode.Forbidden,
          message: "Fresh authentication is required."
        });
    };
  }
}

@:noCompletion
final class GameCarryRouterRuntime {
  public static function formatError(
    options:TrpcErrorFormatterOptions<GameCarryRpcContext>
  ):GameCarryRpcErrorShape {
    final context = options.ctx.orNull();
    final applicationCause = readApplicationCause(options.error.cause);
    final procedure = procedureForPath(options.path.orNull());
    final extension = applicationCause != null
      && applicationCause.procedure == procedure
      ? applicationExtension(applicationCause)
      : protocolExtension(
          procedure,
          context == null ? null : context.requestId
        );

    // Construct a new data object instead of spreading the default shape.
    // The default development shape can contain a native stack trace.
    return {
      message: options.shape.message,
      code: options.shape.code,
      data: {
        code: options.shape.data.code,
        httpStatus: options.shape.data.httpStatus,
        path: options.shape.data.path,
        gamecarry: extension
      }
    };
  }

  public static function inputParser<Value>(schema:RpcSchema<Value>):TrpcParser<Value>
    return parser(schema, true);

  public static function outputParser<Value>(schema:RpcSchema<Value>):TrpcParser<Value>
    return parser(schema, false);

  static function parser<Value>(schema:RpcSchema<Value>, input:Bool):TrpcParser<Value> {
    return raw -> switch schema.decode(raw) {
      case Success(value): value;
      case Failure(_):
        throw input
          ? new TrpcError({
              code: TrpcErrorCode.BadRequest,
              message: "The request does not match the procedure contract."
            })
          : internalError();
    };
  }

  public static function invoke<Input, Output, HandlerContext>(
    procedure:GameCarryProcedureDef<Input, Output, HandlerContext>,
    handler:GameCarryAsyncHandler<Input, Output, HandlerContext>,
    options:GameCarryRpcTypes.GameCarryHandlerOptions<Input, HandlerContext>,
    requestId:String,
    reportFailure:GameCarryRpcFailureReporter
  ):Promise<Output> {
    try {
      return handler(options).then(
        outcome -> finish(procedure, requestId, outcome, reportFailure),
        _ -> rejectUnexpected(
          procedure.id,
          requestId,
          options.signal,
          reportFailure
        )
      );
    } catch (_:Dynamic) {
      // JavaScript permits throwing any value. This audited native exception
      // boundary does not expose the caught value or its message.
      return Promise.reject(isAborted(options.signal)
        ? cancelledError()
        : reportUnexpected(
            procedure.id,
            requestId,
            reportFailure
          ));
    }
  }

  static function finish<Input, Output, HandlerContext>(
    procedure:GameCarryProcedureDef<Input, Output, HandlerContext>,
    requestId:String,
    outcome:Outcome<Output, RpcApplicationError>,
    reportFailure:GameCarryRpcFailureReporter
  ):Output {
    return switch outcome {
      case Success(value): value;
      case Failure(error): throw applicationError(procedure, requestId, error, reportFailure);
    };
  }

  static function applicationError<Input, Output, HandlerContext>(
    procedure:GameCarryProcedureDef<Input, Output, HandlerContext>,
    requestId:String,
    error:RpcApplicationError,
    reportFailure:GameCarryRpcFailureReporter
  ):TrpcError {
    if (!isDeclared(procedure, error.code)) {
      reportSafely(reportFailure, {
        procedure: procedure.id,
        requestId: requestId,
        phase: GameCarryRpcFailurePhase.UndeclaredApplicationError
      });
      return internalError();
    }

    final safe = normalizedError(error.code);
    return new TrpcError({
      code: trpcCode(error.code),
      message: safe.message,
      cause: Unknown.fromBoundary({
        formatVersion: GameCarryRpcErrorFormatVersion.V1,
        procedure: procedure.id,
        requestId: requestId,
        application: safe
      })
    });
  }

  static function rejectUnexpected<Output>(
    procedure:GameCarryProcedureId,
    requestId:String,
    signal:Undefinable<TrpcAbortSignal>,
    reportFailure:GameCarryRpcFailureReporter
  ):Output {
    if (isAborted(signal))
      throw cancelledError();
    throw reportUnexpected(procedure, requestId, reportFailure);
  }

  static function reportUnexpected(
    procedure:GameCarryProcedureId,
    requestId:String,
    reportFailure:GameCarryRpcFailureReporter
  ):TrpcError {
    reportSafely(reportFailure, {
      procedure: procedure,
      requestId: requestId,
      phase: GameCarryRpcFailurePhase.HandlerRejected
    });
    return internalError();
  }

  public static function isAborted(signal:Undefinable<TrpcAbortSignal>):Bool {
    final present = signal.orNull();
    return present != null && present.aborted;
  }

  public static function cancelledError():TrpcError
    return new TrpcError({
      code: TrpcErrorCode.ClientClosedRequest,
      message: "The request was cancelled."
    });

  public static function internalError():TrpcError
    return new TrpcError({
      code: TrpcErrorCode.InternalServerError,
      message: "The request could not be completed."
    });

  static function isDeclared<Input, Output, HandlerContext>(
    procedure:GameCarryProcedureDef<Input, Output, HandlerContext>,
    code:RpcErrorCode
  ):Bool {
    return switch procedure.businessErrorSet {
      case Catalog: code == RpcErrorCode.CatalogUnavailable;
      case DeleteArchive:
        code == RpcErrorCode.ArchiveAccessDenied
        || code == RpcErrorCode.ArchiveNotFound
        || code == RpcErrorCode.ArchiveDigestConflict
        || code == RpcErrorCode.ArchiveIdempotencyConflict
        || code == RpcErrorCode.ArchiveDeleteFailed;
    };
  }

  public static function reportSafely(
    reporter:GameCarryRpcFailureReporter,
    report:GameCarryRpcTypes.GameCarryRpcFailureReport
  ):Void {
    try {
      reporter(report);
    } catch (_:Dynamic) {
      // Reporting is best-effort. A faulty native reporter cannot replace the
      // fixed public RPC error with its own exception text.
    }
  }

  static function normalizedError(code:RpcErrorCode):RpcApplicationError {
    final facts = switch code {
      case CatalogUnavailable:
        {message: "The archive catalog is temporarily unavailable.", retry: RpcRetry.Backoff};
      case ArchiveAccessDenied:
        {message: "This account cannot access the archive.", retry: RpcRetry.Never};
      case ArchiveNotFound:
        {message: "The archive was not found.", retry: RpcRetry.Never};
      case ArchiveDigestConflict:
        {message: "The archive changed after it was selected.", retry: RpcRetry.UserAction};
      case ArchiveIdempotencyConflict:
        {message: "The idempotency key refers to another operation.", retry: RpcRetry.UserAction};
      case ArchiveDeleteFailed:
        {message: "The archive could not be deleted.", retry: RpcRetry.Backoff};
      case _:
        {message: "The request could not be completed.", retry: RpcRetry.Never};
    };
    return {
      formatVersion: RpcErrorFormatVersion.V1,
      code: code,
      message: facts.message,
      retry: facts.retry,
      details: [],
      issues: []
    };
  }

  static function procedureForPath(path:Null<String>):Null<GameCarryProcedureId> {
    return switch path {
      case GameCarryProcedureId.ArchiveCatalog:
        GameCarryProcedureId.ArchiveCatalog;
      case GameCarryProcedureId.ArchiveDelete:
        GameCarryProcedureId.ArchiveDelete;
      case _:
        null;
    };
  }

  static function applicationExtension(cause:{
    final procedure:GameCarryProcedureId;
    final requestId:String;
    final application:RpcApplicationError;
  }):GameCarryRpcErrorExtension {
    return {
      formatVersion: GameCarryRpcErrorFormatVersion.V1,
      requestId: cause.requestId,
      procedure: cause.procedure,
      application: cause.application
    };
  }

  static function protocolExtension(
    procedure:Null<GameCarryProcedureId>,
    requestId:Null<String>
  ):GameCarryRpcErrorExtension {
    return {
      formatVersion: GameCarryRpcErrorFormatVersion.V1,
      requestId: requestId,
      procedure: procedure,
      application: null
    };
  }

  static function readApplicationCause(
    raw:Undefinable<js.lib.Error>
  ):Null<{
    final procedure:GameCarryProcedureId;
    final requestId:String;
    final application:RpcApplicationError;
  }> {
    final value = raw.orNull();
    if (value == null)
      return null;
    final container = Unknown.fromBoundary(value);
    final formatVersion = ownString(container, "formatVersion");
    final procedureText = ownString(container, "procedure");
    final requestId = ownString(container, "requestId");
    final applicationRaw = switch SafeRpcRecord.readOwn(container, "application") {
      case Present(application): application;
      case Missing | Unsafe: return null;
    };
    if (formatVersion != GameCarryRpcErrorFormatVersion.V1
      || requestId == null)
      return null;
    final procedure = procedureForPath(procedureText);
    if (procedure == null)
      return null;
    return switch RpcApplicationErrorRpcSchema.instance.decode(applicationRaw) {
      case Success(application): {
          procedure: procedure,
          requestId: requestId,
          application: application
        };
      case Failure(_): null;
    };
  }

  static function ownString(container:Unknown, name:String):Null<String> {
    return switch SafeRpcRecord.readOwn(container, name) {
      case Present(value): UnknownNarrow.string(value);
      case Missing | Unsafe: null;
    };
  }

  static function trpcCode(code:RpcErrorCode):TrpcErrorCode {
    return switch code {
      case ArchiveAccessDenied: TrpcErrorCode.Forbidden;
      case ArchiveNotFound: TrpcErrorCode.NotFound;
      case ArchiveDigestConflict: TrpcErrorCode.PreconditionFailed;
      case ArchiveIdempotencyConflict: TrpcErrorCode.Conflict;
      case CatalogUnavailable | ArchiveDeleteFailed: TrpcErrorCode.ServiceUnavailable;
      case _: TrpcErrorCode.InternalServerError;
    };
  }
}
