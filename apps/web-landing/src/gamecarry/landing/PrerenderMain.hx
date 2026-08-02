package gamecarry.landing;

import genes.ts.Imports;

/** Build-time host for every Haxe-authored public landing route. */
@:jsx_inline_markup
class PrerenderMain {
	static function main():Void {
		final outputRoot = Sys.args()[0];
		if (outputRoot == null || outputRoot == "")
			throw "Expected the pre-render output root";

		final renderToString:genes.react.Element->String = Imports.namedImport("react-dom/server", "renderToString");
		final routes = LandingRoutes.all();
		for (route in routes) {
			final body = renderToString(route.render());
			final clientScript = route.clientEntry == null ? "" : '  <script type="module" src="${route.clientEntry}"></script>\n';
			final html = '<!doctype html>\n'
				+ '<html lang="en">\n'
				+ '<head>\n'
				+ '  <meta charset="UTF-8" />\n'
				+ '  <meta name="viewport" content="width=device-width, initial-scale=1.0" />\n'
				+ '  <meta name="description" content="${route.description}" />\n'
				+ '  <title>${route.title}</title>\n'
				+ '  <link rel="stylesheet" href="${route.stylesheetHref}" />\n'
				+ '</head>\n'
				+ '<body>'
				+ body
				+ '\n'
				+ clientScript
				+ '</body>\n'
				+ '</html>\n';

			final output = outputRoot + "/" + route.outputFile;
			final separator = output.lastIndexOf("/");
			if (separator > 0)
				NodeFs.mkdirSync(output.substr(0, separator), {recursive: true});
			NodeFs.writeFileSync(output, html, "utf8");
		}

		final releaseRoutes:Array<LandingReleaseRoute> = routes.map(route -> ({
			path: route.route.value(),
			document: route.outputFile,
			browserEntry: route.clientEntry != null
		}));
		final routePlan = {
			schemaVersion: "gamecarry.landing-route-plan@1",
			deployable: "gamecarry:deployable:web-landing",
			routes: releaseRoutes
		};
		NodeFs.writeFileSync(outputRoot + "/release-route-plan.json", haxe.Json.stringify(routePlan, null, "  ") + "\n", "utf8");
	}
}
