import type { DesktopPreloadBridge } from '../src-gen/gamecarry/desktop/DesktopBridge';

declare global {
  interface Window {
    readonly gamecarryDesktop: Readonly<DesktopPreloadBridge>;
  }
}

export {};
