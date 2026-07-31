package gamecarry.contracts;

import gamecarry.contracts.Common.CapabilityStatus;

typedef CapabilityReport = {
  final formatVersion:String;
  final platform:String;
  final generatedAt:String;
  final capabilities:Array<CapabilityStatus>;
}
