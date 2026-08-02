package gamecarry.landing;

/** Stable public paths owned by the static landing deployable. */
enum abstract LandingRoute(String) to String {
	final Home = "/";
	final Download = "/download";

	/** Returns the exact public path used in release records. */
	public inline function value():String {
		return this;
	}
}
