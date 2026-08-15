package gamecarry.ops.cml;

import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Outcome;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.FieldInvalid;
import gamecarry.ops.cml.GameCarrySystemMarkup.GameCarrySystemMarkupChild;

/** Lowers readable GameCarry system tags through the normal schema validator. **/
class GameCarrySystemMarkupAuthoring {
	public static function systemFromMarkup(markup:GameCarrySystemMarkup):Outcome<GameCarrySystem, Array<Diagnostic>> {
		final applications:Array<ApplicationSpec> = [];
		final routes:Array<PublicRouteSpec> = [];
		var authorityBoundary:Null<String> = null;
		final diagnostics:Array<Diagnostic> = [];
		for (child in markup.children) {
			switch child {
				case Application(value): applications.push(value);
				case Route(value): routes.push(value);
				case AuthorityBoundary(value):
					if (authorityBoundary != null) {
						diagnostics.push(DiagnosticTools.errorCode(FieldInvalid,
							"gamecarry.system markup must contain exactly one authorityBoundary child"));
					} else {
						authorityBoundary = value;
					}
			}
		}
		if (authorityBoundary == null) {
			diagnostics.push(DiagnosticTools.errorCode(FieldInvalid,
				"gamecarry.system markup must contain exactly one authorityBoundary child"));
		}
		if (diagnostics.length > 0) {
			diagnostics.sort(caf.protocol.Ordering.compareDiagnostics);
			return Err(diagnostics);
		}
		final value:GameCarrySystem = {
			id: markup.id,
			title: markup.title,
			owner: markup.owner,
			scope: markup.scope,
			provenance: markup.provenance,
			applications: applications,
			publicOriginId: markup.publicOriginId,
			publicHostname: markup.publicHostname,
			routes: routes,
			authorityBoundary: authorityBoundary == null ? "" : authorityBoundary
		};
		return switch GameCarrySystemSchema.encode(value) {
			case Ok(wire):
				final schemaDiagnostics = GameCarrySystemSchema.validate(wire);
				schemaDiagnostics.length == 0 ? Ok(value) : Err(schemaDiagnostics);
			case Err(schemaDiagnostics): Err(schemaDiagnostics);
		};
	}
}
