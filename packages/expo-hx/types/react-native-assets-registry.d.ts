/**
 * TypeScript view of React Native 0.86's Flow-typed asset registry.
 *
 * React Native publishes `registry.js` with these exact Flow fields but no
 * declaration file. Expo imports only `PackagerAsset`. Keep this compatibility
 * declaration aligned with the pinned React Native source until upstream
 * publishes the TypeScript declaration.
 */
declare module '@react-native/assets-registry/registry' {
  export type AssetDestPathResolver = 'android' | 'generic';

  export type PackagerAsset = {
    readonly __packager_asset: boolean;
    readonly fileSystemLocation: string;
    readonly httpServerLocation: string;
    readonly width: number | null;
    readonly height: number | null;
    readonly scales: number[];
    readonly hash: string;
    readonly name: string;
    readonly type: string;
    readonly resolver?: AssetDestPathResolver;
  };

  export function registerAsset(asset: PackagerAsset): number;
  export function getAssetByID(assetId: number): PackagerAsset;
}
