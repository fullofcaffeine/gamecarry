package gamecarry.auth;

/** A bounded description of how the runtime authenticated this session. */
enum AuthenticationMethod {
  Password;
  OAuth(provider:String);
  Passkey;
  DeviceCode;
  ApiKey;
}
