import {Disposable, AlreadyDisposed, OwnedDisposable} from "./Disposable.js"
import {CallbackList, ListCell, Callback} from "./Callback.js"
import {Register} from "../../genes/Register.js"
import type {LinkObject} from "./Callback.js"

export interface SignalObject<T> extends Disposable {
	listen(handler: ((arg0: T) => void)): LinkObject;
}
export const SignalObject = function() {};
SignalObject.__isInterface__ = true;

export class Disposed extends (Register.inherits(AlreadyDisposed) as typeof AlreadyDisposed) {
	constructor() {
		// @ts-ignore
		super();
	}
	[Register.new](...args: never[]): void;
	[Register.new](): void {
		Register.unsafeCast<Function>(super[Register.new]).call(this);
	}
	listen(cb: ((arg0: any) => void)): LinkObject {
		return Register.unsafeCast<LinkObject>(null);
	}
	static get __name__(): string {
		return "tink.core._Signal.Disposed"
	}
	static get __interfaces__(): Function[] {
		return [SignalObject]
	}
	static get __super__(): Function {
		return AlreadyDisposed
	}
	get __class__(): Function {
		return Disposed
	}
}
Register.setHxClass("tink.core._Signal.Disposed", Disposed);

export class Suspendable<T> extends Register.inherits() {
	constructor(activate: ((fire: ((arg0: T) => void)) => LinkObject), init: (((arg0: OwnedDisposable) => void)) | null = null) {
		super(activate, init);
	}
	declare handlers: CallbackList<T>;
	declare activate: (fire: ((arg0: T) => void)) => LinkObject;
	declare init: (((arg0: OwnedDisposable) => void)) | null;
	declare subscription: LinkObject;
	declare disposed: boolean;
	[Register.new](...args: never[]): void;
	[Register.new](activate: ((fire: ((arg0: T) => void)) => LinkObject), init: (((arg0: OwnedDisposable) => void)) | null = null): void {
		this.handlers = new CallbackList<T>();
		this.activate = activate;
		this.init = init;
		const _gthis: Suspendable<T> = this;
		this.handlers.ondrain = function () {
			const this1: LinkObject = _gthis.subscription;
			if (this1 != null) {
				this1.cancel();
			};
		};
		this.handlers.onfill = function () {
			if (init != null) {
				const f: ((arg0: OwnedDisposable) => void) = init;
				init = null;
				f(_gthis);
			};
			_gthis.subscription = activate((o=>Register.bind(o, o.invoke))(_gthis.handlers));
		};
	}
	get_disposed(): boolean {
		return this.handlers.disposeHandlers == null;
	}
	dispose(): void {
		this.handlers.dispose();
	}
	ondispose(handler: (() => void)): void {
		this.handlers.ondispose(handler);
	}
	listen(cb: ((arg0: T) => void)): LinkObject {
		const _this: CallbackList<T> = this.handlers;
		if (_this.disposeHandlers == null) {
			return Register.unsafeCast<LinkObject>(null);
		} else {
			const node: ListCell<T> = new ListCell<T>(cb, _this);
			_this.cells.push(node);
			if (_this.used++ == 0) {
				const fn: (() => void) = _this.onfill;
				if (Callback.depth < 500) {
					Callback.depth++;
					fn();
					Callback.depth--;
				} else {
					Callback.defer(fn);
				};
			};
			return node;
		};
	}
	static get __name__(): string {
		return "tink.core._Signal.Suspendable"
	}
	static get __interfaces__(): Function[] {
		return [OwnedDisposable, SignalObject]
	}
	get __class__(): Function {
		return Suspendable
	}
}
Register.setHxClass("tink.core._Signal.Suspendable", Suspendable);

Register.seedProtoField(Suspendable, "handlers");

Register.seedProtoField(Suspendable, "activate");

Register.seedProtoField(Suspendable, "init");

Register.seedProtoField(Suspendable, "subscription");

Object.defineProperty(Suspendable.prototype, "disposed", {
	get: function <T>(this: Suspendable<T>) { return this.get_disposed(); },
});

export class SignalTrigger<T> extends Register.inherits() {
	constructor() {
		super();
	}
	declare disposed: boolean;
	declare handlers: CallbackList<T>;
	[Register.new](...args: never[]): void;
	[Register.new](): void {
		this.handlers = new CallbackList<T>();
	}
	get_disposed(): boolean {
		return this.handlers.disposeHandlers == null;
	}
	dispose(): void {
		this.handlers.dispose();
	}
	ondispose(d: (() => void)): void {
		this.handlers.ondispose(d);
	}
	listen(cb: ((arg0: T) => void)): LinkObject {
		const _this: CallbackList<T> = this.handlers;
		if (_this.disposeHandlers == null) {
			return Register.unsafeCast<LinkObject>(null);
		} else {
			const node: ListCell<T> = new ListCell<T>(cb, _this);
			_this.cells.push(node);
			if (_this.used++ == 0) {
				const fn: (() => void) = _this.onfill;
				if (Callback.depth < 500) {
					Callback.depth++;
					fn();
					Callback.depth--;
				} else {
					Callback.defer(fn);
				};
			};
			return node;
		};
	}
	static get __name__(): string {
		return "tink.core.SignalTrigger"
	}
	static get __interfaces__(): Function[] {
		return [OwnedDisposable, SignalObject]
	}
	get __class__(): Function {
		return SignalTrigger
	}
}
Register.setHxClass("tink.core.SignalTrigger", SignalTrigger);

Object.defineProperty(SignalTrigger.prototype, "disposed", {
	get: function <T>(this: SignalTrigger<T>) { return this.get_disposed(); },
});

Register.seedProtoField(SignalTrigger, "handlers");

//# sourceMappingURL=Signal.ts.map
