package gamecarry.contracts;

import gamecarry.contracts.Common.ItemReceipt;
import gamecarry.contracts.Common.OperationOutcome;
import gamecarry.contracts.Common.PluginRef;

typedef OperationReceipt = {
  final formatVersion:String;
  final operationId:String;
  final planDigest:String;
  final startedAt:String;
  final finishedAt:String;
  final outcome:OperationOutcome;
  final itemResults:Array<ItemReceipt>;
  final warnings:Array<String>;
  final engineVersion:String;
  final plugin:PluginRef;
}
