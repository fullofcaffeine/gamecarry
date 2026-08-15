package gamecarry.ops.test;

/** Proves that mismatched or overbroad GameCarry test-run facts fail closed. **/
class TestRunLifecycleNegativeMain {
	static function main():Void {
		TestRunLifecycleTestSupport.assertNegativeCases();
		Sys.print("gamecarry-test-run-negative-ok");
	}
}
