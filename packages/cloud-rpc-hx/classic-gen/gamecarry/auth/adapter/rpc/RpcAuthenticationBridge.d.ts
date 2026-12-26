import {AuthenticationState} from "../../AuthenticationState.js"

export const adoptRpcAuthentication: (raw: unknown) => AuthenticationState<string> | null
export const authenticated: (state: Readonly<Record<string, unknown>>) => AuthenticationState<string> | null
export const ownRecord: (object: Readonly<Record<string, unknown>>, name: string) => Readonly<Record<string, unknown>> | null
export const ownString: (object: Readonly<Record<string, unknown>>, name: string) => string | null
export const ownFiniteNumber: (object: Readonly<Record<string, unknown>>, name: string) => number | null
export const ownArray: (object: Readonly<Record<string, unknown>>, name: string) => unknown[] | null

//# sourceMappingURL=RpcAuthenticationBridge.d.ts.map
