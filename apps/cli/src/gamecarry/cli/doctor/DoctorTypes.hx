package gamecarry.cli.doctor;

@:ts.type("'gamecarry.doctor@1'")
enum abstract DoctorSchemaVersion(String) from String to String {
  final V1 = "gamecarry.doctor@1";
}

@:ts.type("'healthy' | 'degraded' | 'unsupported' | 'internalFailure'")
enum abstract DoctorStatus(String) from String to String {
  final Healthy = "healthy";
  final Degraded = "degraded";
  final Unsupported = "unsupported";
  final InternalFailure = "internalFailure";
}

@:ts.type("'warning' | 'error'")
enum abstract DoctorDiagnosticSeverity(String) from String to String {
  final Warning = "warning";
  final Error = "error";
}

typedef DoctorDiagnostic = {
  final code:String;
  final severity:DoctorDiagnosticSeverity;
  final message:String;
}

typedef DoctorProvider = {
  final id:String;
  final available:Bool;
}

typedef DoctorProbeSnapshot = {
  final nodeVersion:String;
  final platform:String;
  final architecture:String;
  final platformSupported:Bool;
  final writableTemp:Bool;
  final providers:Array<DoctorProvider>;
  final diagnostics:Array<DoctorDiagnostic>;
}

typedef DoctorPinnedDependency = {
  final version:String;
  final revision:String;
}

typedef DoctorBuildToolchain = {
  final node:String;
  final pnpm:String;
  final haxe:String;
  final lix:String;
  final typescript:String;
  final genes:DoctorPinnedDependency;
  final tinkCli:DoctorPinnedDependency;
}

typedef DoctorToolchain = {
  /** Observed from the process that is executing this command. */
  final runtimeNode:String;
  /** Embedded from the reviewed build lock, not rediscovered on the user's machine. */
  final build:DoctorBuildToolchain;
}

typedef DoctorPlatform = {
  final name:String;
  final architecture:String;
  final supported:Bool;
}

typedef DoctorCapabilities = {
  final writableTemp:Bool;
}

typedef DoctorReport = {
  final schemaVersion:DoctorSchemaVersion;
  final status:DoctorStatus;
  final exitCode:DoctorExitCode;
  final product:String;
  final version:String;
  final toolchain:DoctorToolchain;
  final platform:DoctorPlatform;
  final capabilities:DoctorCapabilities;
  final providers:Array<DoctorProvider>;
  final diagnostics:Array<DoctorDiagnostic>;
}
@:ts.type("0 | 10 | 20 | 70")
enum abstract DoctorExitCode(Int) from Int to Int {
  final Healthy = 0;
  final Degraded = 10;
  final Unsupported = 20;
  /** Matches the conventional EX_SOFTWARE code for an unexpected internal failure. */
  final InternalFailure = 70;
}
