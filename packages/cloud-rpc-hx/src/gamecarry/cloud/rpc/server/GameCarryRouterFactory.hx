package gamecarry.cloud.rpc.server;

import gamecarry.auth.AuthenticationState;
import gamecarry.cloud.rpc.RpcSchema;
import gamecarry.cloud.rpc.server.GameCarryProcedureCatalog;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryAppRouter;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryArchiveRouter;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryAsyncHandler;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryAuthenticatedRpcContext;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryProcedureDef;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryProcedureId;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcContext;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcFailurePhase;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcFailureReporter;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcHandlers;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcRuntimeOptions;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcContextBuilder;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcError;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcErrorCode;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcMiddlewareBuilder;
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
  final t = contextBuilder.create();

  final authenticated:TrpcMiddlewareBuilder<GameCarryRpcContext, GameCarryAuthenticatedRpcContext> =
    t.middleware(options -> {
      final context:GameCarryAuthenticatedRpcContext = switch options.ctx.authentication {
        case Anonymous:
          throw new TrpcError({
            code: TrpcErrorCode.Unauthorized,
            message: "Authentication is required."
          });
        case Authenticated(principal):
          {
            requestId: options.ctx.requestId,
            principalId: principal.id
          };
      };
      return options.next.invoke({ctx: context});
    });

  final catalog = GameCarryProcedureCatalog.catalog();
  final deleteArchive = GameCarryProcedureCatalog.deleteArchive();
  final reportFailure = options.reportFailure;
  final archive:GameCarryArchiveRouter = t.router({
    catalog: t.procedure
      .use(authenticated)
      .input(GameCarryRouterRuntime.inputParser(catalog.input))
      .output(GameCarryRouterRuntime.outputParser(catalog.output))
      .query(options -> GameCarryRouterRuntime.invoke(
        catalog,
        handlers.catalog,
        {ctx: options.ctx, input: options.input, signal: options.signal},
        reportFailure
      )),
    delete: t.procedure
      .use(authenticated)
      .input(GameCarryRouterRuntime.inputParser(deleteArchive.input))
      .output(GameCarryRouterRuntime.outputParser(deleteArchive.output))
      .mutation(options -> GameCarryRouterRuntime.invoke(
        deleteArchive,
        handlers.deleteArchive,
        {ctx: options.ctx, input: options.input, signal: options.signal},
        reportFailure
      ))
  });

  return t.router({archive: archive});
}

@:noCompletion
final class GameCarryRouterRuntime {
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

  public static function invoke<Input, Output>(
    procedure:GameCarryProcedureDef<Input, Output>,
    handler:GameCarryAsyncHandler<Input, Output>,
    options:GameCarryRpcTypes.GameCarryHandlerOptions<Input>,
    reportFailure:GameCarryRpcFailureReporter
  ):Promise<Output> {
    try {
      return handler(options).then(
        outcome -> finish(procedure, options.ctx.requestId, outcome, reportFailure),
        _ -> rejectUnexpected(
          procedure.id,
          options.ctx.requestId,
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
            options.ctx.requestId,
            reportFailure
          ));
    }
  }

  static function finish<Input, Output>(
    procedure:GameCarryProcedureDef<Input, Output>,
    requestId:String,
    outcome:Outcome<Output, RpcApplicationError>,
    reportFailure:GameCarryRpcFailureReporter
  ):Output {
    return switch outcome {
      case Success(value): value;
      case Failure(error): throw applicationError(procedure, requestId, error, reportFailure);
    };
  }

  static function applicationError<Input, Output>(
    procedure:GameCarryProcedureDef<Input, Output>,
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
      cause: Unknown.fromBoundary(safe)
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

  static function isAborted(signal:Undefinable<TrpcAbortSignal>):Bool {
    final present = signal.orNull();
    return present != null && present.aborted;
  }

  static function cancelledError():TrpcError
    return new TrpcError({
      code: TrpcErrorCode.ClientClosedRequest,
      message: "The request was cancelled."
    });

  static function internalError():TrpcError
    return new TrpcError({
      code: TrpcErrorCode.InternalServerError,
      message: "The request could not be completed."
    });

  static function isDeclared<Input, Output>(
    procedure:GameCarryProcedureDef<Input, Output>,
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

  static function reportSafely(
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
