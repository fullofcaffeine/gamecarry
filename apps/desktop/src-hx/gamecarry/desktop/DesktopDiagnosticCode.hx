package gamecarry.desktop;

/**
  Validates stable machine-readable codes that can cross a desktop boundary.

  A code can identify a documented outcome, for example
  `bundle.verification.cancelled`. It cannot contain a path, native error, or
  other free-form text that could disclose private host details.
**/
class DesktopDiagnosticCode {
  static final PATTERN = ~/^[a-z][a-z0-9]*(?:[.-][a-z0-9]+)*$/;
  public static inline final MAX_LENGTH = 128;

  public static function isValid(value:String):Bool
    return value.length <= MAX_LENGTH && PATTERN.match(value);
}
