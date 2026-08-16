package gamecarry.cloud.rpc.proof;

import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcBuiltRouter;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcMutationProcedure;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcQueryProcedure;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcDefaultErrorShape;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcRootTypes;

typedef RpcContext = {
  final requestId:String;
  final principal:Null<String>;
}

typedef ProtectedRpcContext = {
  final requestId:String;
  final principal:String;
}

typedef ProofRootTypes = TrpcRootTypes<RpcContext, TrpcDefaultErrorShape>;

typedef ArchiveProcedureRecord = {
  final catalog:TrpcQueryProcedure<String, String>;
  final delete:TrpcMutationProcedure<Int, Bool>;
}

typedef ArchiveRouter = TrpcBuiltRouter<ProofRootTypes, ArchiveProcedureRecord>;

typedef ProofRouterRecord = {
  final archive:ArchiveProcedureRecord;
}

typedef ProofAppRouter = TrpcBuiltRouter<ProofRootTypes, ProofRouterRecord>;
