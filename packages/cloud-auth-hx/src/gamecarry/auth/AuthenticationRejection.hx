package gamecarry.auth;

/** Safe host-authentication failures that never contain credential material. */
enum AuthenticationRejection {
  InvalidCredential;
  UntrustedOrigin;
  ExpiredSession;
  StaleSession;
  UnsupportedCredentialMode;
  ProviderUnavailable;
}
