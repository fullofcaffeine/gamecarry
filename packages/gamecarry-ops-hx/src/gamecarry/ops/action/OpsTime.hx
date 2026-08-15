package gamecarry.ops.action;

import caf.protocol.Rfc3339Timestamp;

/** Converts Cafetera's validated UTC timestamp subset to epoch milliseconds. **/
class OpsTime {
	public static function unixMilliseconds(value:Rfc3339Timestamp):Float {
		final raw = value.toString();
		final year = integer(raw, 0, 4);
		final month = integer(raw, 5, 2) - 1;
		final day = integer(raw, 8, 2);
		final hour = integer(raw, 11, 2);
		final minute = integer(raw, 14, 2);
		final second = integer(raw, 17, 2);
		final dot = raw.indexOf(".");
		final milliseconds = dot < 0 ? 0 : fractionMilliseconds(raw.substring(dot + 1, raw.length - 1));
		return daysSinceUnixEpoch(year, month + 1, day) * 86400000.0
			+ hour * 3600000.0
			+ minute * 60000.0
			+ second * 1000.0
			+ milliseconds;
	}

	static function integer(value:String, start:Int, length:Int):Int {
		final parsed = Std.parseInt(value.substr(start, length));
		if (parsed == null) {
			throw "validated timestamp contains an invalid number";
		}
		return parsed;
	}

	static function fractionMilliseconds(value:String):Int {
		final normalized = (value + "000").substr(0, 3);
		final parsed = Std.parseInt(normalized);
		return parsed == null ? 0 : parsed;
	}

	/**
		Returns the proleptic Gregorian day number with the civil-date algorithm.

		`DateTools.makeUtc` is not available on the eval target that runs the pure
		conformance tests. This target-neutral calculation keeps policy results
		independent of the machine time zone.
	**/
	static function daysSinceUnixEpoch(year:Int, month:Int, day:Int):Int {
		final adjustedYear = year - (month <= 2 ? 1 : 0);
		final era = Std.int(adjustedYear / 400);
		final yearOfEra = adjustedYear - era * 400;
		final adjustedMonth = month + (month > 2 ? -3 : 9);
		final dayOfYear = Std.int((153 * adjustedMonth + 2) / 5) + day - 1;
		final dayOfEra = yearOfEra * 365 + Std.int(yearOfEra / 4) - Std.int(yearOfEra / 100) + dayOfYear;
		return era * 146097 + dayOfEra - 719468;
	}
}
