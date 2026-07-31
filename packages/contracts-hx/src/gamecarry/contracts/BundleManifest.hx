package gamecarry.contracts;

import gamecarry.contracts.Common.PluginRef;

typedef BundleManifest = {
  final formatVersion:String;
  final bundleId:String;
  final createdAt:String;
  final engineVersion:String;
  final sourcePlatform:String;
  final plugin:PluginRef;
  final artifacts:Array<Artifact>;
  /** Canonical unsigned base-10 text. */
  final totalBytes:String;
  final manifestDigest:String;
}
