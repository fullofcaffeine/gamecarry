import {Register} from "../../genes/Register.js"

/**
 *
 * An object that will be disposed at the end of life cycle.
 *
 * This interface only gives access to observing the disposed status,
 * but not allow disposing the object. For that @see OwnedDisposable
 *
 * Diposable objects should be satisfy the following conditions:
 *
 * - disposal should be implemented in such a way that the `disposed` property becomes `true`,
 *   then all handlers supplied to `ondispose` are invoked and then the actual teardown is performed
 *
 * - calling out from a disposable (e.g. by means of callbacks) to other objects mid-method may lead to disposal
 *   and therefore methods should be implemented in one of two ways:
 *
 *   - control should only be transferred outside at the end of a method
 *   - methods should be implemented in an abortable fashion, check for disposal when control is transferred back
 *   - and skip the remaining method (and possibly rollback already performed actions)
 *
 * - a diposable that is disposed should gracefully noop out any method calls performed on it:
 *
 *   - methods should return null objects
 *   - if the disposable has an error signaling mechanism, it can be used to communicate the occurence of such calls
 *   - methods returning promises should return failing promises
 *   - methods returning futures should preferably return futures yielding null objects, or alternatively
 */
export interface Disposable {
	get_disposed(): boolean;
	disposed: boolean;
	ondispose(d: (() => void)): void;
}
export const Disposable = function() {};
Disposable.__isInterface__ = true;

/**
 * A disposable object that also exposes the means to dispose it.
 */
export interface OwnedDisposable extends Disposable {
	dispose(): void;
}
export const OwnedDisposable = function() {};
OwnedDisposable.__isInterface__ = true;

/**
 * A simple implementation of the OwnedDisposable,
 * where actual disposal is passed in via the constructor.
 */
export class SimpleDisposable extends Register.inherits() {
	constructor(dispose: (() => void)) {
		super(dispose);
	}
	declare f: () => void;
	declare disposeHandlers: (() => void)[] | null;
	declare disposed: boolean;
	[Register.new](...args: never[]): void;
	[Register.new](dispose: (() => void)): void {
		this.disposeHandlers = [];
		this.f = dispose;
	}
	get_disposed(): boolean {
		return this.disposeHandlers == null;
	}
	ondispose(d: (() => void)): void {
		const _g: (() => void)[] | null = this.disposeHandlers;
		if (_g == null) {
			d();
		} else {
			const v: (() => void)[] = _g;
			v.push(d);
		};
	}
	dispose(): void {
		const _g_1: (() => void)[] | null = this.disposeHandlers;
		if (_g_1 != null) {
			const v: (() => void)[] = _g_1;
			this.disposeHandlers = null;
			const f: (() => void) = this.f;
			this.f = SimpleDisposable.noop;
			f();
			let _g1: number = 0;
			while (_g1 < v.length) {
				const h: (() => void) = v[_g1]!;
				++_g1;
				h();
			};
		};
	}
	static noop(): void {
	}
	static get __name__(): string {
		return "tink.core.SimpleDisposable"
	}
	static get __interfaces__(): Function[] {
		return [OwnedDisposable]
	}
	get __class__(): Function {
		return SimpleDisposable
	}
}
Register.setHxClass("tink.core.SimpleDisposable", SimpleDisposable);

Register.seedProtoField(SimpleDisposable, "f");

Register.seedProtoField(SimpleDisposable, "disposeHandlers");

Object.defineProperty(SimpleDisposable.prototype, "disposed", {
	get: function (this: SimpleDisposable) { return this.get_disposed(); },
});

export class AlreadyDisposed extends Register.inherits() {
	constructor() {
		super();
	}
	declare disposed: boolean;
	[Register.new](...args: never[]): void;
	[Register.new](): void {
	}
	get_disposed(): boolean {
		return true;
	}
	ondispose(d: (() => void)): void {
		d();
	}
	dispose(): void {
	}
	static get __name__(): string {
		return "tink.core.AlreadyDisposed"
	}
	static get __interfaces__(): Function[] {
		return [OwnedDisposable]
	}
	get __class__(): Function {
		return AlreadyDisposed
	}
}
Register.setHxClass("tink.core.AlreadyDisposed", AlreadyDisposed);

Object.defineProperty(AlreadyDisposed.prototype, "disposed", {
	get: function (this: AlreadyDisposed) { return this.get_disposed(); },
});

//# sourceMappingURL=Disposable.ts.map
