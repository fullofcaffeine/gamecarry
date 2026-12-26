package gamecarry.desktop.renderer.shell;

/** The places of the application. A person is in exactly one. */
enum abstract Place(String) to String {
  final AtLibrary = "library";
  final AtGame = "game";
  final AtCheck = "check";
}

class Places {
  /** The name in the window header and in a back button. */
  public static function name(place:Place):String
    return switch place {
      case AtLibrary: "Library";
      case AtGame: "Minecraft Bedrock";
      case AtCheck: "Check a backup file";
    };
}
