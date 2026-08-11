package gamecarry.desktop;

enum abstract DesktopShellStatusSchema(String) to String {
  final V1 = "gamecarry.desktop-shell-status@1";
}

enum abstract DesktopRuntime(String) to String {
  final Electron = "electron";
}

enum abstract DesktopAuthority(String) to String {
  final PresentationOnly = "presentation-only";
}

typedef DesktopShellStatus = {
  final schemaVersion:DesktopShellStatusSchema;
  final runtime:DesktopRuntime;
  final authority:DesktopAuthority;
  final exposesPrivilegedCommands:Bool;
}

typedef DesktopPreloadBridge = {
  final status:DesktopShellStatus;
}

/**
  Returns the complete renderer-visible desktop status for the containment
  proof. No command, host path, credential, or Electron object crosses it.
**/
@:genes.moduleFunction("desktopShellStatus")
function desktopShellStatus():DesktopShellStatus {
  return {
    schemaVersion: V1,
    runtime: Electron,
    authority: PresentationOnly,
    exposesPrivilegedCommands: false
  };
}

/** Constructs the complete inert value copied into the page environment. */
@:genes.moduleFunction("desktopPreloadBridge")
function desktopPreloadBridge():DesktopPreloadBridge {
  return {status: desktopShellStatus()};
}
