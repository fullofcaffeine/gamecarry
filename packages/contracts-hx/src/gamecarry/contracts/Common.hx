package gamecarry.contracts;

/** Stable string vocabulary shared by serialized contracts. */
enum abstract PortabilityClass(String) from String to String {
  final CrossPlatform = "crossPlatform";
  final SameGameFamily = "sameGameFamily";
  final SamePlatform = "samePlatform";
  final SameInstallation = "sameInstallation";
  final AccountManaged = "accountManaged";
  final Protected = "protected";
  final Unknown = "unknown";
}

enum abstract SensitivityClass(String) from String to String {
  final Public = "public";
  final Personal = "personal";
  final Sensitive = "sensitive";
  final Secret = "secret";
}

enum abstract ConsistencyRequirement(String) from String to String {
  final LiveSafe = "liveSafe";
  final QuiescenceRecommended = "quiescenceRecommended";
  final QuiescenceRequired = "quiescenceRequired";
}

enum abstract RestoreMechanism(String) from String to String {
  final DirectCopy = "directCopy";
  final Merge = "merge";
  final NativeImport = "nativeImport";
  final GuidedExternalFlow = "guidedExternalFlow";
  final InstallRecipe = "installRecipe";
  final Unsupported = "unsupported";
}

enum abstract OperationOutcome(String) from String to String {
  final Succeeded = "succeeded";
  final PartiallySucceeded = "partiallySucceeded";
  final Failed = "failed";
  final Cancelled = "cancelled";
}

typedef PluginRef = {
  final id:String;
  final version:String;
}

typedef ArtifactSource = {
  final rootId:String;
  final relativePath:String;
}

typedef CapabilityStatus = {
  final id:String;
  final available:Bool;
  final reason:Null<String>;
}

typedef RestoreAction = {
  final artifactId:String;
  final mechanism:RestoreMechanism;
  final destinationRootId:String;
}

typedef ItemReceipt = {
  final itemId:String;
  final outcome:OperationOutcome;
  final message:Null<String>;
}

typedef PluginGame = {
  final id:String;
  final displayName:String;
  final editions:Array<String>;
}

typedef EngineCompatibility = {
  final minimum:String;
  final maximumMajor:Int;
}

typedef InstallationRule = {
  final id:String;
  final platform:String;
  final edition:String;
  final rootKind:String;
}

typedef ArtifactRule = {
  final id:String;
  final root:String;
  final path:String;
  final kind:String;
  final portability:PortabilityClass;
}
