package gamecarry.auth;

/** Safe denial categories that reveal no credential or resource details. */
enum AuthorizationDenial {
  AuthenticationRequired;
  PermissionRequired;
  FreshAuthenticationRequired;
}
