package gamecarry.cli.doctor;

import gamecarry.cli.doctor.DoctorTypes.DoctorReport;

class DoctorFormatter {
  public static function human(report:DoctorReport):String {
    final providers = report.providers.length == 0
      ? "none in this build"
      : report.providers.map(provider -> '${provider.id} (${provider.available ? "available" : "unavailable"})').join(", ");
    final lines = [
      '${report.product} doctor: ${report.status}',
      'Version: ${report.version}',
      'Runtime: Node ${report.toolchain.runtimeNode}',
      'Platform: ${report.platform.name}/${report.platform.architecture} (${report.platform.supported ? "supported" : "unsupported"})',
      'Writable temporary space: ${report.capabilities.writableTemp ? "yes" : "no"}',
      'Providers: $providers',
      'Build pins: Haxe ${report.toolchain.build.haxe}, Genes ${report.toolchain.build.genes.version} (${report.toolchain.build.genes.revision})'
    ];
    for (diagnostic in report.diagnostics)
      lines.push('${diagnostic.severity} ${diagnostic.code}: ${diagnostic.message}');
    return lines.join("\n");
  }
}
