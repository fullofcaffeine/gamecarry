package gamecarry.cloud.rpc.proof;

import gamecarry.cloud.rpc.proof.TrpcTypes.ProofAppRouter;
import gamecarry.cloud.rpc.proof.TrpcTypes.RpcContext;
import gamecarry.cloud.rpc.trpc.TrpcClient.TrpcClientBindings;
import gamecarry.cloud.rpc.trpc.TrpcClient.TrpcClientError;
import gamecarry.cloud.rpc.trpc.TrpcClient.TrpcClientPromise;
import gamecarry.cloud.rpc.trpc.TrpcClient.TrpcLink;
import gamecarry.cloud.rpc.trpc.TrpcClient.TrpcUntypedClient;
import gamecarry.cloud.rpc.trpc.TrpcFetch.TrpcFetchBindings;
import gamecarry.cloud.rpc.trpc.TrpcWeb.TrpcAbortSignal;
import gamecarry.cloud.rpc.trpc.TrpcWeb.TrpcRequest;
import gamecarry.cloud.rpc.trpc.TrpcWeb.TrpcResponse;
import genes.ts.Undefinable;
import genes.ts.Unknown;
import js.lib.Promise;

@:expose("createProofClient")
@:genes.moduleFunction("createProofClient")
function createProofClient(url:String):TrpcUntypedClient<ProofAppRouter> {
  final link:TrpcLink<ProofAppRouter> = TrpcClientBindings.httpLink({url: url});
  return TrpcClientBindings.create({links: [link]});
}

@:expose("queryProofClient")
@:genes.moduleFunction("queryProofClient")
function queryProofClient(client:TrpcUntypedClient<ProofAppRouter>,
    input:Unknown, signal:TrpcAbortSignal):TrpcClientPromise<Unknown> {
  return client.query("archive.catalog", input, {signal: signal});
}

@:expose("mutateProofClient")
@:genes.moduleFunction("mutateProofClient")
function mutateProofClient(client:TrpcUntypedClient<ProofAppRouter>,
    input:Unknown, signal:TrpcAbortSignal):TrpcClientPromise<Unknown> {
  return client.mutation("archive.delete", input, {signal: signal});
}

@:expose("handleProofFetch")
@:genes.moduleFunction("handleProofFetch")
function handleProofFetch(router:ProofAppRouter,
    request:TrpcRequest):Promise<TrpcResponse> {
  return TrpcFetchBindings.handle({
    endpoint: "/trpc",
    allowBatching: false,
    req: request,
    router: router,
    createContext: _ -> {
      final context:RpcContext = {
        requestId: "request-fetch",
        principal: "account-proof"
      };
      return context;
    },
    onError: options -> {
      options.error.code;
      options.input;
      options.path;
      options.type;
    }
  });
}

@:expose("readProofClientErrorData")
@:genes.moduleFunction("readProofClientErrorData")
function readProofClientErrorData(
    error:TrpcClientError<ProofAppRouter>):Undefinable<Unknown> {
  return error.data;
}
