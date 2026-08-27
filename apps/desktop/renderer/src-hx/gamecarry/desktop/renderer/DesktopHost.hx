package gamecarry.desktop.renderer;

import gamecarry.desktop.DesktopBridge.DesktopShellStatus;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyResponse;
import gamecarry.desktop.DesktopOperationAdapter.DesktopSharedOperationEvent;
import js.lib.Promise;

/**
 * Renderer-only view of the immutable preload capability.
 *
 * This extern describes the exact value installed by Electron contextBridge.
 * It does not import Electron, expose an IPC channel, or grant filesystem
 * access. Every value is validated again by the Haxe-owned preload and main
 * process boundaries.
 */
@:native("window.gamecarryDesktop")
extern class DesktopHost {
  public static function status():Promise<DesktopShellStatus>;
  public static function selectSource(request:DesktopSourceSelectRequest):Promise<DesktopSourceSelectResponse>;
  public static function verifyBundle(request:DesktopVerifyRequest):Promise<DesktopVerifyResponse>;
  public static function cancelOperation(request:DesktopCancelRequest):Promise<DesktopCancelResponse>;
  public static function onOperationEvent(listener:DesktopSharedOperationEvent->Void):Void->Void;
}

/** Exact secure-context browser API used to distinguish renderer lifetimes. */
@:native("window.crypto")
extern class DesktopRendererCrypto {
  public static function randomUUID():String;
}
