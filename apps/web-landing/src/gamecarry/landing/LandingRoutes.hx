package gamecarry.landing;

import genes.react.Element;

/** The explicit route table for the one GameCarry landing deployable. */
class LandingRoutes {
	/** Returns every route in deterministic publication order. */
	public static function all():Array<LandingRouteDefinition> {
		final HomePage:Void->Element = LandingPage.Component;
		final DownloadPageView:Void->Element = DownloadPage.Component;

		return [
			{
				route: LandingRoute.Home,
				outputFile: "index.html",
				title: "GameCarry · Carry the world. Keep the proof.",
				description: "GameCarry creates verifiable game archives you can keep locally, move between devices, or store wherever you trust.",
				stylesheetHref: "../src/styles.css",
				clientEntry: "../src-gen/client/index.tsx",
				render: HomePage
			},
			{
				route: LandingRoute.Download,
				outputFile: "download/index.html",
				title: "Download GameCarry · Release status",
				description: "See which GameCarry surfaces are ready, what is planned, and the integrity evidence every public download must carry.",
				stylesheetHref: "../../src/styles.css",
				clientEntry: null,
				render: DownloadPageView
			}
		];
	}
}
