package gamecarry.desktop;

import electronhx.utility.UtilityProcess;
import electronhx.utility.UtilityProcess.UtilityProcessExitEvent;
import electronhx.utility.UtilityProcess.UtilityProcessHost;
import electronhx.utility.UtilityProcess.UtilityProcessMessageEvent;
import electronhx.utility.UtilityProcess.UtilityProcessSpawnEvent;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopUtilityProcessFactory;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopUtilityProcessPort;
import genes.ts.Unknown;

/** Electron adapter for the application-owned utility-process supervisor port. */
class ElectronDesktopUtilityProcessFactory implements DesktopUtilityProcessFactory {
  public function new() {}

  public function fork(modulePath:String):DesktopUtilityProcessPort
    return new ElectronDesktopUtilityProcess(
      UtilityProcessHost.fork(modulePath));
}

private class ElectronDesktopUtilityProcess implements DesktopUtilityProcessPort {
  final process:UtilityProcess;

  public function new(process:UtilityProcess)
    this.process = process;

  public function onSpawn(listener:Void->Void):Void {
    process.onSpawn(UtilityProcessSpawnEvent.Spawn, listener);
  }

  public function onMessage(listener:Unknown->Void):Void {
    process.onMessage(UtilityProcessMessageEvent.Message, listener);
  }

  public function onExit(listener:Int->Void):Void {
    process.onExit(UtilityProcessExitEvent.Exit, listener);
  }

  public function postMessage(message:Unknown):Void
    process.postMessage(message);

  public function kill():Bool
    return process.kill();
}
