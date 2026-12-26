import {Timer} from "../../haxe/Timer.js"
import {Exception} from "../../haxe/Exception.js"
import {SimpleDisposable} from "./Disposable.js"
import {Register} from "../../genes/Register.js"

export class Callback {
	declare static depth: number;
	static defer(f: (() => void)): void {
		Timer.delay(f, 0);
	}
	static get __name__(): string {
		return "tink.core._Callback.Callback_Impl_"
	}
	get __class__(): Function {
		return Callback
	}
}
Register.setHxClass("tink.core._Callback.Callback", Callback);


Callback.depth = 0
export interface LinkObject {
	cancel(): void;
}
export const LinkObject = function() {};
LinkObject.__isInterface__ = true;

export class CallbackLinkRef extends Register.inherits() {
	constructor() {
		super();
	}
	declare link: LinkObject;
	[Register.new](...args: never[]): void;
	[Register.new](): void {
	}
	cancel(): void {
		const this1: LinkObject = this.link;
		if (this1 != null) {
			this1.cancel();
		};
	}
	static get __name__(): string {
		return "tink.core.CallbackLinkRef"
	}
	static get __interfaces__(): Function[] {
		return [LinkObject]
	}
	get __class__(): Function {
		return CallbackLinkRef
	}
}
Register.setHxClass("tink.core.CallbackLinkRef", CallbackLinkRef);

Register.seedProtoField(CallbackLinkRef, "link");

export class SimpleLink extends Register.inherits() {
	constructor(f: (() => void)) {
		super(f);
	}
	declare f: () => void;
	[Register.new](...args: never[]): void;
	[Register.new](f: (() => void)): void {
		this.f = f;
	}
	cancel(): void {
		if (this.f != null) {
			this.f();
			this.f = Register.unsafeCast<(() => void)>(null);
		};
	}
	static get __name__(): string {
		return "tink.core.SimpleLink"
	}
	static get __interfaces__(): Function[] {
		return [LinkObject]
	}
	get __class__(): Function {
		return SimpleLink
	}
}
Register.setHxClass("tink.core.SimpleLink", SimpleLink);

Register.seedProtoField(SimpleLink, "f");

export class LinkPair extends Register.inherits() {
	constructor(a: LinkObject, b: LinkObject) {
		super(a, b);
	}
	declare a: LinkObject;
	declare b: LinkObject;
	declare dissolved: boolean;
	[Register.new](...args: never[]): void;
	[Register.new](a: LinkObject, b: LinkObject): void {
		this.dissolved = false;
		this.a = a;
		this.b = b;
	}
	cancel(): void {
		if (!this.dissolved) {
			this.dissolved = true;
			const this1: LinkObject = this.a;
			if (this1 != null) {
				this1.cancel();
			};
			const this2: LinkObject = this.b;
			if (this2 != null) {
				this2.cancel();
			};
			this.a = Register.unsafeCast<LinkObject>(null);
			this.b = Register.unsafeCast<LinkObject>(null);
		};
	}
	static get __name__(): string {
		return "tink.core._Callback.LinkPair"
	}
	static get __interfaces__(): Function[] {
		return [LinkObject]
	}
	get __class__(): Function {
		return LinkPair
	}
}
Register.setHxClass("tink.core._Callback.LinkPair", LinkPair);

Register.seedProtoField(LinkPair, "a");

Register.seedProtoField(LinkPair, "b");

Register.seedProtoField(LinkPair, "dissolved");

export class ListCell<T> extends Register.inherits() {
	constructor(cb: (((arg0: T) => void)) | null, list: CallbackList<T>) {
		super(cb, list);
	}
	declare cb: (arg0: T) => void;
	declare list: CallbackList<T>;
	[Register.new](...args: never[]): void;
	[Register.new](cb: (((arg0: T) => void)) | null, list: CallbackList<T>): void {
		if (cb == null) {
			throw Exception.thrown("callback expected but null received");
		};
		this.cb = cb;
		this.list = list;
	}
	cancel(): void {
		if (this.list != null) {
			const list: CallbackList<T> = this.list;
			this.cb = Register.unsafeCast<((arg0: T) => void)>(null);
			this.list = Register.unsafeCast<CallbackList<T>>(null);
			if (--list.used <= list.cells.length >> 1) {
				list.compact();
			};
		};
	}
	static get __name__(): string {
		return "tink.core._Callback.ListCell"
	}
	static get __interfaces__(): Function[] {
		return [LinkObject]
	}
	get __class__(): Function {
		return ListCell
	}
}
Register.setHxClass("tink.core._Callback.ListCell", ListCell);

Register.seedProtoField(ListCell, "cb");

Register.seedProtoField(ListCell, "list");

export class CallbackList<T> extends (Register.inherits(SimpleDisposable) as typeof SimpleDisposable) {
	constructor(destructive?: boolean) {
		// @ts-ignore
		super(destructive);
	}
	declare destructive: boolean;
	declare cells: ListCell<T>[];
	declare used: number;
	declare queue: (() => void)[];
	declare busy: boolean;
	declare ondrain: () => void;
	declare onfill: () => void;
	[Register.new](...args: never[]): void;
	[Register.new](destructive?: boolean): void {
		if (destructive == null) {
			destructive = false;
		};
		this.onfill = function () {
		};
		this.ondrain = function () {
		};
		this.busy = false;
		this.queue = [];
		this.used = 0;
		const _gthis: CallbackList<T> = this;
		Register.unsafeCast<Function>(super[Register.new]).call(this, function () {
			if (!_gthis.busy) {
				_gthis.destroy();
			};
		});
		this.destructive = destructive;
		this.cells = [];
	}
	destroy(): void {
		let _g: number = 0;
		const _g1: ListCell<T>[] = this.cells;
		while (_g < _g1.length) {
			const c: ListCell<T> = _g1[_g]!;
			++_g;
			c.cb = Register.unsafeCast<((arg0: T) => void)>(null);
			c.list = Register.unsafeCast<CallbackList<T>>(null);
		};
		this.queue = Register.unsafeCast<(() => void)[]>(null);
		this.cells = Register.unsafeCast<ListCell<T>[]>(null);
		if (this.used > 0) {
			this.used = 0;
			const fn: (() => void) = this.ondrain;
			if (Callback.depth < 500) {
				Callback.depth++;
				fn();
				Callback.depth--;
			} else {
				Callback.defer(fn);
			};
		};
	}
	invoke(data: T): void {
		const _gthis: CallbackList<T> = this;
		if (Callback.depth < 500) {
			Callback.depth++;
			if (_gthis.disposeHandlers != null) {
				if (_gthis.busy) {
					if (_gthis.destructive != true) {
						const _g_1: CallbackList<T> = _gthis;
						const data1: T = data;
						const tmp: (() => void) = function () {
							_g_1.invoke(data1);
						};
						_gthis.queue.push(tmp);
					};
				} else {
					_gthis.busy = true;
					if (_gthis.destructive) {
						_gthis.dispose();
					};
					const length: number = _gthis.cells.length;
					let _g_2: number = 0;
					const _g1_1: number = length;
					while (_g_2 < _g1_1) {
						const i: number = _g_2++;
						const _this: ListCell<T> = _gthis.cells[i]!;
						if (_this.list != null) {
							_this.cb(data);
						};
					};
					_gthis.busy = false;
					if (_gthis.disposeHandlers == null) {
						_gthis.destroy();
					} else {
						if (_gthis.used < _gthis.cells.length) {
							_gthis.compact();
						};
						if (_gthis.queue.length > 0) {
							((_gthis.queue.shift() ?? null)!)();
						};
					};
				};
			};
			Callback.depth--;
		} else {
			Callback.defer(function () {
				if (_gthis.disposeHandlers != null) {
					if (_gthis.busy) {
						if (_gthis.destructive != true) {
							const _g_3: CallbackList<T> = _gthis;
							const data1: T = data;
							const tmp: (() => void) = function () {
								_g_3.invoke(data1);
							};
							_gthis.queue.push(tmp);
						};
					} else {
						_gthis.busy = true;
						if (_gthis.destructive) {
							_gthis.dispose();
						};
						const length: number = _gthis.cells.length;
						let _g_4: number = 0;
						const _g1_2: number = length;
						while (_g_4 < _g1_2) {
							const i: number = _g_4++;
							const _this: ListCell<T> = _gthis.cells[i]!;
							if (_this.list != null) {
								_this.cb(data);
							};
						};
						_gthis.busy = false;
						if (_gthis.disposeHandlers == null) {
							_gthis.destroy();
						} else {
							if (_gthis.used < _gthis.cells.length) {
								_gthis.compact();
							};
							if (_gthis.queue.length > 0) {
								((_gthis.queue.shift() ?? null)!)();
							};
						};
					};
				};
			});
		};
	}
	compact(): void {
		if (this.busy) {
			return;
		} else if (this.used == 0) {
			this.resize(0);
			const fn: (() => void) = this.ondrain;
			if (Callback.depth < 500) {
				Callback.depth++;
				fn();
				Callback.depth--;
			} else {
				Callback.defer(fn);
			};
		} else {
			let compacted: number = 0;
			let _g_5: number = 0;
			const _g1_3: number = this.cells.length;
			while (_g_5 < _g1_3) {
				const i: number = _g_5++;
				const _g1_4: ListCell<T> = this.cells[i]!;
				const _g2: CallbackList<T> = _g1_4.list;
				if (_g1_4.cb != null) {
					const v: ListCell<T> = _g1_4;
					if (compacted != i) {
						this.cells[compacted] = v;
					};
					if (++compacted == this.used) {
						break;
					};
				};
			};
			this.resize(this.used);
		};
	}
	resize(length: number): void {
		this.cells.length = length;
	}
	static get __name__(): string {
		return "tink.core.CallbackList"
	}
	static get __super__(): Function {
		return SimpleDisposable
	}
	get __class__(): Function {
		return CallbackList
	}
}
Register.setHxClass("tink.core.CallbackList", CallbackList);

Register.seedProtoField(CallbackList, "destructive");

Register.seedProtoField(CallbackList, "cells");

Register.seedProtoField(CallbackList, "used");

Register.seedProtoField(CallbackList, "queue");

Register.seedProtoField(CallbackList, "busy");

Register.seedProtoField(CallbackList, "ondrain");

Register.seedProtoField(CallbackList, "onfill");

//# sourceMappingURL=Callback.ts.map
