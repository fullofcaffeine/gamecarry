package gamecarry.ops.cli;

import haxe.Json;
import gamecarry.ops.cli.devbox.DevboxReport;
import gamecarry.ops.cli.devbox.DevboxService;
import gamecarry.ops.cli.native.ProjectLayout;
import gamecarry.ops.devbox.DevboxPlanDecision;

typedef CafopsVersion = {
	final schema:String;
	final product:String;
	final version:String;
	final implementationDigest:String;
	final cafeteriaRevision:String;
}

/** Closed operator entrypoint. No command, shell, or adapter name is user data. **/
class Main {
	public static function main():Void {
		final rawArguments = Sys.args();
		final arguments = rawArguments.length > 0 && rawArguments[0] == "--" ? rawArguments.slice(1) : rawArguments;
		if (arguments.length == 0 || (arguments.length == 1 && (arguments[0] == "help" || arguments[0] == "--help"))) {
			write(help() + "\n");
			return;
		}
		if (arguments.length == 1 && arguments[0] == "version") {
			write(Json.stringify(version()) + "\n");
			return;
		}
		if (arguments.length == 2 && arguments[0] == "dev") {
			try {
				final layout = ProjectLayout.resolve();
				switch arguments[1] {
					case "setup":
						write(DevboxReport.setup(DevboxService.setup(layout)));
					case "inspect":
						write(DevboxReport.inspect(DevboxService.plan(layout)));
					case "plan":
						write(DevboxReport.plan(DevboxService.plan(layout)));
					case "verify":
						final run = DevboxService.plan(layout);
						write(DevboxReport.verify(run));
						if (run.evaluation.decision != DevboxPlanDecision.NoChange)
							Sys.exit(1);
					case _:
						return unknown();
				}
				return;
			} catch (_:haxe.Exception) {
				final message = arguments[1] == "setup" ? "cafops: dev setup failed; local setup state may need inspection\n" : "cafops: the read-only devbox command failed closed; no effect was attempted\n";
				Sys.stderr().writeString(message);
				Sys.exit(1);
			}
		}
		unknown();
	}

	static function unknown():Void {
		Sys.stderr().writeString("cafops: unrecognized command\n\n" + help() + "\n");
		Sys.exit(2);
	}

	static function write(value:String):Void {
		js.Node.process.stdout.write(value);
	}

	static function version():CafopsVersion {
		final build = BuildProvenance.current();
		return {
			schema: "gamecarry.cafops-version@1",
			product: "GameCarry Ops",
			version: "0.0.0",
			implementationDigest: build.implementationDigest,
			cafeteriaRevision: build.cafeteriaRevision
		};
	}

	static function help():String {
		return [
			"GameCarry Ops (cafops)",
			"",
			"Usage:",
			"  cafops version",
			"  cafops dev setup",
			"  cafops dev inspect",
			"  cafops dev plan",
			"  cafops dev verify",
			"",
			"The dev commands are being introduced as one closed, preview-first workflow."
		].join("\n");
	}
}
