package gamecarry.contracts;

import gamecarry.contracts.Common.RestoreAction;

typedef RestorePlan = {
  final formatVersion:String;
  final operationId:String;
  final bundleId:String;
  final targetInstallationId:String;
  final actions:Array<RestoreAction>;
  final conflicts:Array<String>;
  final rollbackRequired:Bool;
  final warnings:Array<String>;
}
