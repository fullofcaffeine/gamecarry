package gamecarry.contracts;

typedef Installation = {
  final formatVersion:String;
  final id:String;
  final gameId:String;
  final edition:String;
  final platform:String;
  final channel:Null<String>;
  /** Opaque capability identifiers; these are not filesystem paths. */
  final rootIds:Array<String>;
  final evidence:Array<String>;
}
