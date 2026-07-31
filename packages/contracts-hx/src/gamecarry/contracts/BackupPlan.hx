package gamecarry.contracts;

import gamecarry.contracts.Common.PluginRef;

typedef BackupPlan = {
  final formatVersion:String;
  final operationId:String;
  final plugin:PluginRef;
  final source:Installation;
  final artifacts:Array<Artifact>;
  final exclusions:Array<String>;
  final warnings:Array<String>;
  final requiredCapabilities:Array<String>;
  /** Canonical unsigned base-10 text, or null before estimation. */
  final estimatedBytes:Null<String>;
}
