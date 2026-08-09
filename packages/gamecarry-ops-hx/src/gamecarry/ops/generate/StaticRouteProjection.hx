package gamecarry.ops.generate;

/** Maps one exact public path to one admitted static-release file. **/
typedef StaticRouteProjection = {
	final publicPath:String;
	final releasePath:String;
}
