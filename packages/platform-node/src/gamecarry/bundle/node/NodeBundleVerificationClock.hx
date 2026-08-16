package gamecarry.bundle.node;

import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationClock;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationClockResult;
import js.lib.Date;
import tink.core.Outcome;

/** Node host clock that observes the completion time after archive verification. */
class NodeBundleVerificationClock implements BundleVerificationClock {
  public function new() {}

  public function completedAt():BundleVerificationClockResult
    return Success(canonicalTimestamp(new Date().toISOString()));

  /** Removes redundant millisecond zeroes from Node's UTC timestamp. */
  @:allow(gamecarry.bundle.node.test.NodeBundleVerifierTest)
  private static function canonicalTimestamp(iso:String):String {
    final dot = iso.indexOf(".");
    if (dot < 0)
      return iso;
    var fractionEnd = iso.length - 2;
    while (fractionEnd >= dot && iso.charAt(fractionEnd) == "0")
      fractionEnd--;
    return fractionEnd == dot
      ? iso.substr(0, dot) + "Z"
      : iso.substr(0, fractionEnd + 1) + "Z";
  }
}
