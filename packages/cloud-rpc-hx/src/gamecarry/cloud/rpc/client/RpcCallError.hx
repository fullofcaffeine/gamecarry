package gamecarry.cloud.rpc.client;

import gamecarry.cloud.rpc.RpcValidationFailure;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryProcedureId;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcErrorCode;
import gamecarry.contracts.cloud.RpcApplicationError;

/** Safe allowlisted facts for a valid tRPC error response. */
typedef RpcProtocolFailure = {
  final procedure:GameCarryProcedureId;
  final requestId:Null<String>;
  final code:Null<TrpcErrorCode>;
  final httpStatus:Null<Int>;
}

typedef RpcApplicationFailure = {
  final procedure:GameCarryProcedureId;
  final requestId:Null<String>;
  final error:RpcApplicationError;
}

/**
 * Complete safe failure vocabulary exposed by the typed Haxe client.
 *
 * No variant can contain a response body, native error, stack, cause,
 * provider value, credential, or arbitrary transport message.
 */
enum RpcCallError {
  InvalidRequest(failure:RpcValidationFailure);
  Cancelled(procedure:GameCarryProcedureId);
  Transport(procedure:GameCarryProcedureId);
  Protocol(failure:RpcProtocolFailure);
  InvalidResponse(failure:RpcValidationFailure);
  Application(failure:RpcApplicationFailure);
}
