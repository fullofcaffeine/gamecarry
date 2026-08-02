package gamecarry.landing;

import genes.react.Element;

/**
	Everything the build host needs to render one public static route.

	The optional client entry marks a deliberately hydrated page. A missing entry
	means the route remains useful, and completely static, without browser code.
**/
typedef LandingRouteDefinition = {
	final route:LandingRoute;
	final outputFile:String;
	final title:String;
	final description:String;
	final stylesheetHref:String;
	final clientEntry:Null<String>;
	final render:Void->Element;
}
