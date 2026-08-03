/**
 * Calls the public host exactly as an untyped JavaScript consumer can.
 *
 * The paired declaration keeps the TypeScript test itself strict while this
 * runtime fixture proves that an unknown mode still fails closed.
 */
export function authenticateWithRuntimeMode(host, request, mode) {
  return host.authenticate(request, mode);
}
