import {Exception} from "../../haxe/Exception.js"
import {TypedError} from "./Error.js"
import {Register} from "../../genes/Register.js"

export interface Computable {
	isComputed(): boolean;
	compute(): void;
	underlying(): Computable | null;
}
export const Computable = function() {};
Computable.__isInterface__ = true;

export interface LazyObject<T> extends Computable {
	get(): T;
}
export const LazyObject = function() {};
LazyObject.__isInterface__ = true;

export class LazyConst<T> extends Register.inherits() {
	constructor(value: T) {
		super(value);
	}
	declare value: T;
	[Register.new](...args: never[]): void;
	[Register.new](value: T): void {
		this.value = value;
	}
	isComputed(): boolean {
		return true;
	}
	get(): T {
		return this.value;
	}
	compute(): void {
	}
	underlying(): Computable {
		return Register.unsafeCast<Computable>(null);
	}
	static get __name__(): string {
		return "tink.core._Lazy.LazyConst"
	}
	static get __interfaces__(): Function[] {
		return [LazyObject]
	}
	get __class__(): Function {
		return LazyConst
	}
}
Register.setHxClass("tink.core._Lazy.LazyConst", LazyConst);

Register.seedProtoField(LazyConst, "value");

export class LazyFunc<T> extends Register.inherits() {
	constructor(f: (() => T), from: Computable | null = null) {
		super(f, from);
	}
	declare f: ((() => T)) | null;
	declare from: Computable;
	declare result: T | null;
	declare busy: boolean;
	[Register.new](...args: never[]): void;
	[Register.new](f: (() => T), from: Computable | null = null): void {
		this.busy = false;
		this.f = f;
		this.from = Register.unsafeCast<Computable>(from);
	}
	underlying(): Computable {
		return this.from;
	}
	isComputed(): boolean {
		return this.f == null;
	}
	get(): T {
		return Register.unsafeCast<T>(this.result);
	}
	compute(): void {
		if (this.busy) {
			throw Exception.thrown(new TypedError(null, "circular lazyness", {"fileName": "tink/core/Lazy.hx", "lineNumber": 85, "className": "tink.core._Lazy.LazyFunc", "methodName": "compute"}));
		};
		const _g: ((() => T)) | null = this.f;
		if (_g != null) {
			const v: (() => T) = _g;
			this.busy = true;
			this.f = null;
			const _g1: Computable = this.from;
			if (_g1 != null) {
				let cur: Computable = _g1;
				this.from = Register.unsafeCast<Computable>(null);
				const stack: Computable[] = [];
				while (cur != null && !cur.isComputed()) {
					stack.push(cur);
					cur = Register.unsafeCast<Computable>(cur.underlying());
				};
				stack.reverse();
				let _g_1: number = 0;
				while (_g_1 < stack.length) {
					const c: Computable = stack[_g_1]!;
					++_g_1;
					c.compute();
				};
			};
			this.result = v();
			this.busy = false;
		};
	}
	static get __name__(): string {
		return "tink.core._Lazy.LazyFunc"
	}
	static get __interfaces__(): Function[] {
		return [LazyObject]
	}
	get __class__(): Function {
		return LazyFunc
	}
}
Register.setHxClass("tink.core._Lazy.LazyFunc", LazyFunc);

Register.seedProtoField(LazyFunc, "f");

Register.seedProtoField(LazyFunc, "from");

Register.seedProtoField(LazyFunc, "result");

Register.seedProtoField(LazyFunc, "busy");

//# sourceMappingURL=Lazy.ts.map
