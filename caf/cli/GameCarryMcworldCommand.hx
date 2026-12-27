package caf.cli;

import caf.GameCarryCmlSupport.declaration;
import caf.GameCarryCmlSupport.projectScope;
import caf.GameCarryCmlSupport.source;
import caf.cli.contract.CliCommandSurface;
import caf.protocol.AuthoredDeclaration;
import caf.system.cli_surface.CliCommandSurfaceMarkup;
import caf.system.cli_surface.CliSurfaceHxxAuthoring.*;
import caf.system.cli_surface.CliSurfaceMarkupAuthoring.surfaceFromMarkup;
import caf.system.cli_surface.CliSurfaceSchema;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;

/**
	Describes the command `gamecarry mcworld`.

	`apps/cli` implements the command, and it does not read this description.
**/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryMcworldCommand {
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/cli/GameCarryMcworldCommand.hx";

	public static function declarationOf():AuthoredDeclaration {
		final surface = value();
		return declaration(surface.id, CliSurfaceSchema.ref(), source("GameCarry mcworld command CML", SourceUri), projectScope(), surface.provenance,
			CliSurfaceSchema.encode(surface));
	}

	static function value():CliCommandSurface
		return switch surfaceFromMarkup(markup()) {
			case Ok(value): value;
			case Err(diagnostics):
				throw "GameCarry mcworld command CML failed: " + diagnostics.map(item -> item.code.toString() + ":" + item.message).join("|");
		};

	static function markup():CliCommandSurfaceMarkup {
		return
			<commandSurface
				id="caf:gamecarry:cli-command:mcworld"
				owner="caf.system.cli-surface"
				commandVersion={1}
				commandPath={["mcworld"]}
				adapterEntryPoint="mcworld"
				purpose="Make a file for the import in Minecraft from one checked backup."
				mode="pure-service"
				targetRef="caf:gamecarry:service:bundle-zip-export"
				outputSchemaId="gamecarry.mcworld"
				outputSchemaVersion={1}
				help="Checks every byte of one backup of a Minecraft: Bedrock Edition world, writes the same world files into one new .mcworld file, and reads that file again before it gets its name."
				deprecated={false}
				replacementPath={[]}>
				<inputSchema id="caf.cli.invocation" version={1} />
				<declaredEffect>caf.effect.fs.read</declaredEffect>
				<declaredEffect>caf.effect.fs.write</declaredEffect>
				<argument name="file" valueKind="string" required={true} variadic={false} help="The backup file." />
				<option longName="to" valueKind="string" required={true} repeatable={false} allowedValues={[]} conflictsWith={[]} help="The existing folder that receives the file." />
				<option longName="name" valueKind="string" required={false} repeatable={false} allowedValues={[]} conflictsWith={[]} help="The name of the file. Without it, the name of the backup." />
				<option longName="json" valueKind="boolean" required={false} repeatable={false} allowedValues={[]} conflictsWith={[]} help="Print one JSON object and no other text." />
				<example>gamecarry mcworld backups/world.gpb --to files</example>
				<cliNonGoal>It does not start Minecraft, does not import the file, and does not write into a folder of the game.</cliNonGoal>
				<cliNonGoal>It never replaces a file, and it does not prove that Minecraft accepts the new file.</cliNonGoal>
				<cliProvenance label="GameCarry mcworld command CML" uri={SourceUri} role="caf.provenance.authored-by" />
			</commandSurface>;
	}
}
