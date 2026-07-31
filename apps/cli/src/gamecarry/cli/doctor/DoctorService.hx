package gamecarry.cli.doctor;

import gamecarry.cli.doctor.DoctorTypes.DoctorBuildToolchain;
import gamecarry.cli.doctor.DoctorTypes.DoctorDiagnostic;
import gamecarry.cli.doctor.DoctorTypes.DoctorExitCode;
import gamecarry.cli.doctor.DoctorTypes.DoctorProbeSnapshot;
import gamecarry.cli.doctor.DoctorTypes.DoctorReport;
import gamecarry.cli.doctor.DoctorTypes.DoctorStatus;
import gamecarry.cli.doctor.DoctorTypes.DoctorSchemaVersion;

class DoctorService {
  public static inline final SCHEMA_VERSION:DoctorSchemaVersion = V1;
  public static inline final PRODUCT = "GameCarry";
  public static inline final VERSION = "0.0.0";

  public static function evaluate(probe:DoctorProbe):DoctorReport {
    final build:DoctorBuildToolchain = DoctorBuildPins.current();
    try {
      return fromSnapshot(probe.inspect(), build);
    } catch (_:haxe.Exception) {
      final diagnostic:DoctorDiagnostic = {
        code: "doctor.internal.unexpected",
        severity: Error,
        message: "Doctor could not complete because an unexpected internal check failed."
      };
      return {
        schemaVersion: SCHEMA_VERSION,
        status: InternalFailure,
        exitCode: InternalFailure,
        product: PRODUCT,
        version: VERSION,
        toolchain: {runtimeNode: "unknown", build: build},
        platform: {name: "unknown", architecture: "unknown", supported: false},
        capabilities: {writableTemp: false},
        providers: [],
        diagnostics: [diagnostic]
      };
    }
  }

  static function fromSnapshot(snapshot:DoctorProbeSnapshot, build:DoctorBuildToolchain):DoctorReport {
    final diagnostics = snapshot.diagnostics.copy();
    final providers = snapshot.providers.copy();
    providers.sort((left, right) -> Reflect.compare(left.id, right.id));
    for (provider in providers)
      if (!provider.available)
        diagnostics.push({
          code: "doctor.provider.unavailable",
          severity: Warning,
          message: 'The compiled provider ${provider.id} is unavailable in this runtime.'
        });
    if (snapshot.nodeVersion != build.node)
      diagnostics.push({
        code: "doctor.node.versionMismatch",
        severity: Warning,
        message: 'This CLI was built for Node ${build.node}, but it is running on Node ${snapshot.nodeVersion}.'
      });
    final status = statusFor(snapshot, diagnostics);
    return {
      schemaVersion: SCHEMA_VERSION,
      status: status,
      exitCode: exitCodeFor(status),
      product: PRODUCT,
      version: VERSION,
      toolchain: {runtimeNode: snapshot.nodeVersion, build: build},
      platform: {
        name: snapshot.platform,
        architecture: snapshot.architecture,
        supported: snapshot.platformSupported
      },
      capabilities: {writableTemp: snapshot.writableTemp},
      providers: providers,
      diagnostics: diagnostics
    };
  }

  static function statusFor(snapshot:DoctorProbeSnapshot, diagnostics:Array<DoctorDiagnostic>):DoctorStatus {
    if (!snapshot.platformSupported || !snapshot.writableTemp)
      return Unsupported;
    for (diagnostic in diagnostics)
      if (diagnostic.severity == Error)
        return Unsupported;
    return diagnostics.length == 0 ? Healthy : Degraded;
  }

  static function exitCodeFor(status:DoctorStatus):DoctorExitCode
    return switch status {
      case Healthy: DoctorExitCode.Healthy;
      case Degraded: DoctorExitCode.Degraded;
      case Unsupported: DoctorExitCode.Unsupported;
      case InternalFailure: DoctorExitCode.InternalFailure;
      default: DoctorExitCode.InternalFailure;
    };
}
