import {Register} from "../genes/Register.js"

const $global = Register.$global

/**
 * The `Timer` class allows you to create asynchronous timers on platforms that
 * support events.
 *
 * The intended usage is to create an instance of the `Timer` class with a given
 * interval, set its `run()` method to a custom function to be invoked and
 * eventually call `stop()` to stop the `Timer`.
 *
 * Note that a running `Timer` may or may not prevent the program to exit
 * automatically when `main()` returns.
 *
 * It is also possible to extend this class and override its `run()` method in
 * the child class.
 *
 * Notice for threaded targets:
 * `Timer` instances require threads they were created in to run with Haxe's event loops.
 * Main thread of a Haxe program always contains an event loop. For other cases use
 * `sys.thread.Thread.createWithEventLoop` and `sys.thread.Thread.runWithEventLoop` methods.
 */
export const Timer = Register.hxClasses()["haxe.Timer"] =
class Timer extends Register.inherits() {
	[Register.new](time_ms) {
		const me = this;
		this.id = setInterval(function () {
			me.run();
		}, time_ms);
	}

	/**
	 * Stops `this` Timer.
	 *
	 * After calling this method, no additional invocations of `this.run`
	 * will occur.
	 *
	 * It is not possible to restart `this` Timer once stopped.
	 */
	stop() {
		if (this.id == null) {
			return;
		};
		clearInterval(this.id);
		this.id = null;
	}

	/**
	 * This method is invoked repeatedly on `this` Timer.
	 *
	 * It can be overridden in a subclass, or rebound directly to a custom
	 * function:
	 *
	 * ```haxe
	 * var timer = new haxe.Timer(1000); // 1000ms delay
	 * timer.run = function() { ... }
	 * ```
	 *
	 * Once bound, it can still be rebound to different functions until `this`
	 * Timer is stopped through a call to `this.stop`.
	 */
	run() {
	}

	/**
	 * Invokes `f` after `time_ms` milliseconds.
	 *
	 * This is a convenience function for creating a new Timer instance with
	 * `time_ms` as argument, binding its `run()` method to `f` and then stopping
	 * `this` Timer upon the first invocation.
	 *
	 * If `f` is `null`, the result is unspecified.
	 */
	static delay(f, time_ms) {
		const t = new Timer(time_ms);
		t.run = function () {
			t.stop();
			f();
		};
		return t;
	}
	static get __name__() {
		return "haxe.Timer"
	}
	get __class__() {
		return Timer
	}
}
Timer.prototype.id = null;

//# sourceMappingURL=Timer.js.map
