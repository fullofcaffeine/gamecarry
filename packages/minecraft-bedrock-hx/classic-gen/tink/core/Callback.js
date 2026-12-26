import {Timer} from "../../haxe/Timer.js"
import {Exception} from "../../haxe/Exception.js"
import {SimpleDisposable} from "./Disposable.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const Callback = Register.hxClasses()["tink.core._Callback.Callback"] =
class Callback {
	static _new(f) {
		const this1 = f;
		return this1;
	}
	static toFunction(this1) {
		return this1;
	}
	static invoke(this1, data) {
		if (Callback.depth < 500) {
			Callback.depth++;
			this1(data);
			Callback.depth--;
		} else {
			Callback.defer(function () {
				this1(data);
			});
		};
	}
	static fromNiladic(f) {
		return f;
	}
	static fromMany(callbacks) {
		return function (v) {
			let _g = 0;
			while (_g < callbacks.length) {
				const callback = callbacks[_g];
				++_g;
				Callback.invoke(callback, v);
			};
		};
	}
	static defer(f) {
		Timer.delay(f, 0);
	}
	static get __name__() {
		return "tink.core._Callback.Callback_Impl_"
	}
	get __class__() {
		return Callback
	}
}


Callback.depth = 0
Callback.MAX_DEPTH = 500
export const LinkObject = function() {};
LinkObject.__isInterface__ = true;

export const CallbackLinkRef = Register.hxClasses()["tink.core.CallbackLinkRef"] =
class CallbackLinkRef extends Register.inherits() {
	[Register.new]() {
	}
	set_link(param) {
		const this1 = this.link;
		if (this1 != null) {
			this1.cancel();
		};
		return this.link = param;
	}
	cancel() {
		const this1 = this.link;
		if (this1 != null) {
			this1.cancel();
		};
	}
	static get __name__() {
		return "tink.core.CallbackLinkRef"
	}
	static get __interfaces__() {
		return [LinkObject]
	}
	get __class__() {
		return CallbackLinkRef
	}
}
CallbackLinkRef.prototype.link = null;

export const CallbackLink = Register.hxClasses()["tink.core._Callback.CallbackLink"] =
class CallbackLink {
	static _new(link) {
		const this1 = new SimpleLink(link);
		return this1;
	}
	static cancel(this1) {
		if (this1 != null) {
			this1.cancel();
		};
	}
	static dissolve(this1) {
		if (this1 != null) {
			this1.cancel();
		};
	}
	static noop() {
	}
	static toFunction(this1) {
		if (this1 == null) {
			return CallbackLink.noop;
		} else {
			return Register.bind(this1, this1.cancel);
		};
	}
	static toCallback(this1) {
		if (this1 == null) {
			return CallbackLink.noop;
		} else {
			return Register.bind(this1, this1.cancel);
		};
	}
	static fromFunction(f) {
		const this1 = new SimpleLink(f);
		return this1;
	}
	static join(this1, b) {
		return new LinkPair(this1, b);
	}
	static fromMany(callbacks) {
		const this1 = new SimpleLink(function () {
			if (callbacks != null) {
				let _g = 0;
				while (_g < callbacks.length) {
					const cb = callbacks[_g];
					++_g;
					if (cb != null) {
						cb.cancel();
					};
				};
			} else {
				callbacks = null;
			};
		});
		return this1;
	}
	static get __name__() {
		return "tink.core._Callback.CallbackLink_Impl_"
	}
	get __class__() {
		return CallbackLink
	}
}

export const SimpleLink = Register.hxClasses()["tink.core.SimpleLink"] =
class SimpleLink extends Register.inherits() {
	[Register.new](f) {
		this.f = f;
	}
	cancel() {
		if (this.f != null) {
			this.f();
			this.f = null;
		};
	}
	static get __name__() {
		return "tink.core.SimpleLink"
	}
	static get __interfaces__() {
		return [LinkObject]
	}
	get __class__() {
		return SimpleLink
	}
}
SimpleLink.prototype.f = null;

export const LinkPair = Register.hxClasses()["tink.core._Callback.LinkPair"] =
class LinkPair extends Register.inherits() {
	[Register.new](a, b) {
		this.dissolved = false;
		this.a = a;
		this.b = b;
	}
	cancel() {
		if (!this.dissolved) {
			this.dissolved = true;
			const this1 = this.a;
			if (this1 != null) {
				this1.cancel();
			};
			const this2 = this.b;
			if (this2 != null) {
				this2.cancel();
			};
			this.a = null;
			this.b = null;
		};
	}
	static get __name__() {
		return "tink.core._Callback.LinkPair"
	}
	static get __interfaces__() {
		return [LinkObject]
	}
	get __class__() {
		return LinkPair
	}
}
LinkPair.prototype.a = null;
LinkPair.prototype.b = null;
LinkPair.prototype.dissolved = null;

export const ListCell = Register.hxClasses()["tink.core._Callback.ListCell"] =
class ListCell extends Register.inherits() {
	[Register.new](cb, list) {
		if (cb == null) {
			throw Exception.thrown("callback expected but null received");
		};
		this.cb = cb;
		this.list = list;
	}
	invoke(data) {
		if (this.list != null) {
			this.cb(data);
		};
	}
	clear() {
		this.cb = null;
		this.list = null;
	}
	cancel() {
		if (this.list != null) {
			const list = this.list;
			this.cb = null;
			this.list = null;
			if (--list.used <= list.cells.length >> 1) {
				list.compact();
			};
		};
	}
	static get __name__() {
		return "tink.core._Callback.ListCell"
	}
	static get __interfaces__() {
		return [LinkObject]
	}
	get __class__() {
		return ListCell
	}
}
ListCell.prototype.cb = null;
ListCell.prototype.list = null;

export const CallbackList = Register.hxClasses()["tink.core.CallbackList"] =
class CallbackList extends Register.inherits(SimpleDisposable) {
	[Register.new](destructive) {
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
		const _gthis = this;
		super[Register.new](function () {
			if (!_gthis.busy) {
				_gthis.destroy();
			};
		});
		this.destructive = destructive;
		this.cells = [];
	}
	get length() {
		return this.get_length()
	}
	get_length() {
		return this.used;
	}
	release() {
		if (--this.used <= this.cells.length >> 1) {
			this.compact();
		};
	}
	destroy() {
		let _g = 0;
		const _g1 = this.cells;
		while (_g < _g1.length) {
			const c = _g1[_g];
			++_g;
			c.cb = null;
			c.list = null;
		};
		this.queue = null;
		this.cells = null;
		if (this.used > 0) {
			this.used = 0;
			const fn = this.ondrain;
			if (Callback.depth < 500) {
				Callback.depth++;
				fn();
				Callback.depth--;
			} else {
				Callback.defer(fn);
			};
		};
	}
	drain() {
		const fn = this.ondrain;
		if (Callback.depth < 500) {
			Callback.depth++;
			fn();
			Callback.depth--;
		} else {
			Callback.defer(fn);
		};
	}
	add(cb) {
		if (this.disposeHandlers == null) {
			return null;
		};
		const node = new ListCell(cb, this);
		this.cells.push(node);
		if (this.used++ == 0) {
			const fn = this.onfill;
			if (Callback.depth < 500) {
				Callback.depth++;
				fn();
				Callback.depth--;
			} else {
				Callback.defer(fn);
			};
		};
		return node;
	}
	invoke(data) {
		const _gthis = this;
		if (Callback.depth < 500) {
			Callback.depth++;
			if (_gthis.disposeHandlers != null) {
				if (_gthis.busy) {
					if (_gthis.destructive != true) {
						const _g = _gthis;
						const data1 = data;
						const tmp = function () {
							_g.invoke(data1);
						};
						_gthis.queue.push(tmp);
					};
				} else {
					_gthis.busy = true;
					if (_gthis.destructive) {
						_gthis.dispose();
					};
					const length = _gthis.cells.length;
					let _g = 0;
					const _g1 = length;
					while (_g < _g1) {
						const i = _g++;
						const _this = _gthis.cells[i];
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
							(_gthis.queue.shift())();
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
							const _g = _gthis;
							const data1 = data;
							const tmp = function () {
								_g.invoke(data1);
							};
							_gthis.queue.push(tmp);
						};
					} else {
						_gthis.busy = true;
						if (_gthis.destructive) {
							_gthis.dispose();
						};
						const length = _gthis.cells.length;
						let _g = 0;
						const _g1 = length;
						while (_g < _g1) {
							const i = _g++;
							const _this = _gthis.cells[i];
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
								(_gthis.queue.shift())();
							};
						};
					};
				};
			});
		};
	}
	compact() {
		if (this.busy) {
			return;
		} else if (this.used == 0) {
			this.resize(0);
			const fn = this.ondrain;
			if (Callback.depth < 500) {
				Callback.depth++;
				fn();
				Callback.depth--;
			} else {
				Callback.defer(fn);
			};
		} else {
			let compacted = 0;
			let _g = 0;
			const _g1 = this.cells.length;
			while (_g < _g1) {
				const i = _g++;
				const _g1 = this.cells[i];
				const _g2 = _g1.list;
				if (_g1.cb != null) {
					const v = _g1;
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
	resize(length) {
		this.cells.length = length;
	}
	clear() {
		if (this.busy) {
			this.queue.push(Register.bind(this, this.clear));
		};
		let _g = 0;
		const _g1 = this.cells;
		while (_g < _g1.length) {
			const cell = _g1[_g];
			++_g;
			cell.cb = null;
			cell.list = null;
		};
		this.resize(0);
	}
	static get __name__() {
		return "tink.core.CallbackList"
	}
	static get __super__() {
		return SimpleDisposable
	}
	get __class__() {
		return CallbackList
	}
}
CallbackList.prototype.destructive = null;
CallbackList.prototype.cells = null;
CallbackList.prototype.used = null;
CallbackList.prototype.queue = null;
CallbackList.prototype.busy = null;
CallbackList.prototype.ondrain = null;
CallbackList.prototype.onfill = null;

//# sourceMappingURL=Callback.js.map
