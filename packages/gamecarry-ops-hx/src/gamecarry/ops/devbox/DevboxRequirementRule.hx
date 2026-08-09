package gamecarry.ops.devbox;

/** Closed comparison rule for one desired tool fact. **/
enum abstract DevboxRequirementRule(String) to String {
	final ExactVersion = "exact-version";
	final ExactIdentity = "exact-identity";
	final Present = "present";

	public static function fromString(value:String):Null<DevboxRequirementRule> {
		return switch value {
			case "exact-version": ExactVersion;
			case "exact-identity": ExactIdentity;
			case "present": Present;
			case _: null;
		}
	}
}
