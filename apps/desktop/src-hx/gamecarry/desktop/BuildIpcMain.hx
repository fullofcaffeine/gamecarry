package gamecarry.desktop;

import gamecarry.desktop.DesktopIpcMain.installDesktopIpc;
import gamecarry.desktop.DesktopIpcMain.DesktopSourceSelectionPort;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopWorkerSupervisorConfig;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopWorkerSupervisor;
import gamecarry.desktop.ElectronDesktopUtilityProcess.ElectronDesktopUtilityProcessFactory;
import gamecarry.engine.operation.OperationTimeline;

/** Installs the Haxe-owned supervisor, picker port, and exact renderer origin. */
@:expose("installDesktopIpcMain")
@:genes.moduleFunction("installDesktopIpcMain")
function installDesktopIpcMain(config:DesktopWorkerSupervisorConfig,
    selectSource:DesktopSourceSelectionPort):Bool {
  if (selectSource == null)
    return false;
  final supervisor = DesktopWorkerSupervisor.create(config,
    new ElectronDesktopUtilityProcessFactory(), OperationTimeline.MAX_EVENTS);
  if (supervisor == null)
    return false;
  installDesktopIpc(event -> {
    final frame = event.senderFrame;
    return frame != null
      && frame.url == "gamecarry-app://shell/index.html";
  }, supervisor, selectSource);
  return true;
}

/** Haxe composition root; installation is called after Electron app setup. */
class BuildIpcMain {
  static function main():Void {}
}
