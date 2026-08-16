package gamecarry.cloud.rpc.client;

import gamecarry.cloud.rpc.RpcSchema;
import gamecarry.cloud.rpc.RpcValidationFailure;
import gamecarry.cloud.rpc.client.RpcCallError.RpcApplicationFailure;
import gamecarry.cloud.rpc.client.RpcCallError.RpcProtocolFailure;
import gamecarry.cloud.rpc.schema.ExplicitRpcSchema;
import gamecarry.cloud.rpc.schema.RpcApplicationErrorRpcSchema;
import gamecarry.cloud.rpc.schema.RpcSchemaSupport;
import gamecarry.cloud.rpc.schema.SafeRpcRecord;
import gamecarry.cloud.rpc.schema.SafeRpcRecord.RpcPropertyRead;
import gamecarry.cloud.rpc.server.GameCarryProcedureCatalog;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryAppRouter;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryProcedureDef;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryProcedureId;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcErrorFormatVersion;
import gamecarry.cloud.rpc.trpc.TrpcClient.TrpcClientBindings;
import gamecarry.cloud.rpc.trpc.TrpcClient.TrpcClientError;
import gamecarry.cloud.rpc.trpc.TrpcClient.TrpcClientPromise;
import gamecarry.cloud.rpc.trpc.TrpcClient.TrpcLink;
import gamecarry.cloud.rpc.trpc.TrpcClient.TrpcUntypedClient;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcErrorCode;
import gamecarry.cloud.rpc.trpc.TrpcWeb.TrpcAbortSignal;
import gamecarry.contracts.cloud.CatalogInput;
import gamecarry.contracts.cloud.CatalogPage;
import gamecarry.contracts.cloud.DeleteArchiveInput;
import gamecarry.contracts.cloud.DeleteArchiveReceipt;
import gamecarry.contracts.cloud.RpcApplicationError;
import gamecarry.contracts.cloud.RpcErrorCode;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import js.lib.Error.SyntaxError;
import js.lib.Promise;
import tink.core.Outcome;

/**
 * Typed Haxe facade over tRPC's official untyped client and `httpLink`.
 *
 * Input is encoded before dispatch. Successful output and public application
 * failures are decoded before trusted application code can observe them.
 */
@:keep
final class GameCarryRpcClient {
  final client:TrpcUntypedClient<GameCarryAppRouter>;

  public static function connect(url:String):GameCarryRpcClient {
    final link:TrpcLink<GameCarryAppRouter> =
      TrpcClientBindings.httpLink({url: url});
    return new GameCarryRpcClient(
      TrpcClientBindings.create({links: [link]})
    );
  }

  function new(client:TrpcUntypedClient<GameCarryAppRouter>) {
    this.client = client;
  }

  public function catalog(
    input:CatalogInput,
    ?signal:TrpcAbortSignal
  ):Promise<Outcome<CatalogPage, RpcCallError>> {
    final procedure = GameCarryProcedureCatalog.catalog();
    return execute(
      procedure,
      input,
      signal,
      (encoded, activeSignal) -> activeSignal == null
        ? client.query(procedure.id, encoded)
        : client.query(procedure.id, encoded, {signal: activeSignal})
    );
  }

  public function deleteArchive(
    input:DeleteArchiveInput,
    ?signal:TrpcAbortSignal
  ):Promise<Outcome<DeleteArchiveReceipt, RpcCallError>> {
    final procedure = GameCarryProcedureCatalog.deleteArchive();
    return execute(
      procedure,
      input,
      signal,
      (encoded, activeSignal) -> activeSignal == null
        ? client.mutation(procedure.id, encoded)
        : client.mutation(procedure.id, encoded, {signal: activeSignal})
    );
  }

  static function execute<Input, Output, HandlerContext>(
    procedure:GameCarryProcedureDef<Input, Output, HandlerContext>,
    input:Input,
    signal:Null<TrpcAbortSignal>,
    dispatch:(Unknown, Null<TrpcAbortSignal>)->TrpcClientPromise<Unknown>
  ):Promise<Outcome<Output, RpcCallError>> {
    return switch procedure.input.encode(input) {
      case Failure(failure):
        Promise.resolve(Failure(RpcCallError.InvalidRequest(failure)));
      case Success(encoded):
        dispatch(encoded, signal).then(
          raw -> switch procedure.output.decode(raw) {
            case Success(output): Success(output);
            case Failure(failure):
              Failure(RpcCallError.InvalidResponse(failure));
          },
          rejection -> Failure(classifyRejection(
            procedure,
            rejection,
            signal
          ))
        );
    };
  }

  static function classifyRejection<Input, Output, HandlerContext>(
    procedure:GameCarryProcedureDef<Input, Output, HandlerContext>,
    rejection:Unknown,
    signal:Null<TrpcAbortSignal>
  ):RpcCallError {
    // JavaScript promises can reject with any value. The transport extern
    // exposes that value as `Unknown`, and this method never returns or logs it.
    if (signal != null && signal.aborted)
      return RpcCallError.Cancelled(procedure.id);

    final clientError:Null<TrpcClientError<GameCarryAppRouter>> =
      clientError(rejection);
    if (clientError == null)
      return RpcCallError.Transport(procedure.id);

    final rawData = clientError.data.orNull();
    if (rawData == null)
      return hasResponse(clientError) || hasJsonSyntaxFailure(clientError)
        ? RpcCallError.Protocol(protocolFailure(procedure.id))
        : RpcCallError.Transport(procedure.id);

    return switch decodeWireError(rawData, procedure.id) {
      case Failure(_):
        RpcCallError.Protocol(protocolFailure(procedure.id));
      case Success(wire) if (wire.code == TrpcErrorCode.ClientClosedRequest):
        RpcCallError.Cancelled(procedure.id);
      case Success(wire) if (wire.application == null):
        RpcCallError.Protocol({
          procedure: procedure.id,
          requestId: wire.requestId,
          code: wire.code,
          httpStatus: wire.httpStatus
        });
      case Success(wire):
        final application = wire.application;
        if (application == null || !declares(procedure, application.code))
          RpcCallError.Protocol({
            procedure: procedure.id,
            requestId: wire.requestId,
            code: wire.code,
            httpStatus: wire.httpStatus
          });
        else
          RpcCallError.Application({
            procedure: procedure.id,
            requestId: wire.requestId,
            error: application
          });
    };
  }

  static function decodeWireError(
    raw:Unknown,
    expectedProcedure:GameCarryProcedureId
  ):Outcome<{
    final code:TrpcErrorCode;
    final httpStatus:Int;
    final requestId:Null<String>;
    final application:Null<RpcApplicationError>;
  }, RpcValidationFailure> {
    return ExplicitRpcSchema.decode(raw, value -> {
      final data = RpcSchemaSupport.record(value, "$");
      final code = readTrpcCode(data);
      final httpStatus = RpcSchemaSupport.intRange(
        data,
        "httpStatus",
        "$",
        100,
        599
      );
      final path = RpcSchemaSupport.boundedString(
        RpcSchemaSupport.required(data, "path", "$"),
        "$.path",
        128
      );
      if (path != expectedProcedure)
        RpcSchemaSupport.reject(
          "field.procedure",
          "$.path",
          "Expected the requested procedure path."
        );

      final extension = RpcSchemaSupport.record(
        RpcSchemaSupport.required(data, "gamecarry", "$"),
        "$.gamecarry"
      );
      RpcSchemaSupport.exactString(
        extension,
        "formatVersion",
        "$.gamecarry",
        GameCarryRpcErrorFormatVersion.V1
      );
      final procedure = RpcSchemaSupport.boundedString(
        RpcSchemaSupport.required(extension, "procedure", "$.gamecarry"),
        "$.gamecarry.procedure",
        128
      );
      if (procedure != expectedProcedure)
        RpcSchemaSupport.reject(
          "field.procedure",
          "$.gamecarry.procedure",
          "Expected the requested procedure identifier."
        );

      final applicationRaw = RpcSchemaSupport.required(
        extension,
        "application",
        "$.gamecarry"
      );
      final application = UnknownNarrow.isNull(applicationRaw)
        ? null
        : switch RpcApplicationErrorRpcSchema.instance.decode(applicationRaw) {
          case Success(error): error;
          case Failure(failure):
            final issue = failure.issues[0];
            RpcSchemaSupport.reject(
              issue.code,
              '$.gamecarry.application${issue.path.substr(1)}',
              issue.message
            );
        };

      return {
        code: code,
        httpStatus: httpStatus,
        requestId: RpcSchemaSupport.nullableString(
          extension,
          "requestId",
          "$.gamecarry",
          128
        ),
        application: application
      };
    });
  }

  static function readTrpcCode(data:SafeRpcRecord):TrpcErrorCode {
    final value = RpcSchemaSupport.boundedString(
      RpcSchemaSupport.required(data, "code", "$"),
      "$.code",
      32
    );
    return switch value {
      case "PARSE_ERROR": TrpcErrorCode.ParseError;
      case "BAD_REQUEST": TrpcErrorCode.BadRequest;
      case "INTERNAL_SERVER_ERROR": TrpcErrorCode.InternalServerError;
      case "NOT_IMPLEMENTED": TrpcErrorCode.NotImplemented;
      case "BAD_GATEWAY": TrpcErrorCode.BadGateway;
      case "SERVICE_UNAVAILABLE": TrpcErrorCode.ServiceUnavailable;
      case "GATEWAY_TIMEOUT": TrpcErrorCode.GatewayTimeout;
      case "UNAUTHORIZED": TrpcErrorCode.Unauthorized;
      case "PAYMENT_REQUIRED": TrpcErrorCode.PaymentRequired;
      case "FORBIDDEN": TrpcErrorCode.Forbidden;
      case "NOT_FOUND": TrpcErrorCode.NotFound;
      case "METHOD_NOT_SUPPORTED": TrpcErrorCode.MethodNotSupported;
      case "TIMEOUT": TrpcErrorCode.Timeout;
      case "CONFLICT": TrpcErrorCode.Conflict;
      case "PRECONDITION_FAILED": TrpcErrorCode.PreconditionFailed;
      case "PAYLOAD_TOO_LARGE": TrpcErrorCode.PayloadTooLarge;
      case "UNSUPPORTED_MEDIA_TYPE": TrpcErrorCode.UnsupportedMediaType;
      case "UNPROCESSABLE_CONTENT": TrpcErrorCode.UnprocessableContent;
      case "TOO_MANY_REQUESTS": TrpcErrorCode.TooManyRequests;
      case "CLIENT_CLOSED_REQUEST": TrpcErrorCode.ClientClosedRequest;
      case _:
        RpcSchemaSupport.reject(
          "field.trpc-code",
          "$.code",
          "Expected a declared tRPC error code."
        );
    };
  }

  static function declares<Input, Output, HandlerContext>(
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

  static function hasResponse(
    error:TrpcClientError<GameCarryAppRouter>
  ):Bool {
    final meta = error.meta.orNull();
    if (meta == null)
      return false;
    final record = SafeRpcRecord.fromUnknown(meta);
    if (record == null)
      return false;
    return switch record.read("response") {
      case Present(_): true;
      case Missing | Unsafe: false;
    };
  }

  static function hasJsonSyntaxFailure(
    error:TrpcClientError<GameCarryAppRouter>
  ):Bool {
    // `httpLink` records a Response only after JSON parsing succeeds. When a
    // server returns HTML or malformed JSON, the official client instead
    // retains the native SyntaxError as its cause.
    final cause = error.cause.orNull();
    return cause != null && Std.isOfType(cause, SyntaxError);
  }

  static function protocolFailure(
    procedure:GameCarryProcedureId
  ):RpcProtocolFailure {
    return {
      procedure: procedure,
      requestId: null,
      code: null,
      httpStatus: null
    };
  }

  /** Narrows one unknown rejection to the official product client error. */
  static function clientError(
    value:Unknown
  ):Null<TrpcClientError<GameCarryAppRouter>> {
    // Haxe cannot express a TypeScript `instanceof` type guard over `unknown`.
    // Keep the one target check here and return the exact router-bound type.
    return js.Syntax.code(
      "({0}) instanceof {1} ? ({0}) : null",
      value,
      TrpcClientError
    );
  }
}
