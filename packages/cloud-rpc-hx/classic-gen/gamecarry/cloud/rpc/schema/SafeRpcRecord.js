import {UnknownNarrow} from "../../../../genes/ts/UnknownNarrow.js"
import {Register} from "../../../../genes/Register.js"

export const RpcPropertyRead =
Register.hxEnums()["gamecarry.cloud.rpc.schema.RpcPropertyRead"] =
{
	__ename__: "gamecarry.cloud.rpc.schema.RpcPropertyRead",
	Missing: {_hx_name: "Missing", _hx_index: 0, __enum__: "gamecarry.cloud.rpc.schema.RpcPropertyRead"},
	Unsafe: {_hx_name: "Unsafe", _hx_index: 1, __enum__: "gamecarry.cloud.rpc.schema.RpcPropertyRead"},
	Present: Object.assign((value) => ({_hx_index: 2, __enum__: "gamecarry.cloud.rpc.schema.RpcPropertyRead", "value": value}), {_hx_name: "Present", __params__: ["value"]})
}
RpcPropertyRead.__constructs__ = [RpcPropertyRead.Missing, RpcPropertyRead.Unsafe, RpcPropertyRead.Present]
RpcPropertyRead.__empty_constructs__ = [RpcPropertyRead.Missing, RpcPropertyRead.Unsafe]

export const SafeRpcRecord = Register.hxClasses()["gamecarry.cloud.rpc.schema._SafeRpcRecord.SafeRpcRecord"] =
class SafeRpcRecord {
	static fromUnknown(value) {
		try {
			return (() => { const candidate = value; if (typeof candidate !== 'object' || candidate === null || Array.isArray(candidate)) return null; const prototype = Object.getPrototypeOf(candidate); return prototype === Object.prototype || prototype === null ? candidate : null; })();
		}catch (_g) {
			return null;
		};
	}
	static read(this1, name) {
		return SafeRpcRecord.readOwn(this1, name);
	}

	/**
	 * Returns true only when the record has this complete set of own keys.
	 */
	static hasExactKeys(this1, expected) {
		try {
			const actual = Object.keys(this1);
			if (actual.length != expected.length) {
				return false;
			};
			let _g = 0;
			while (_g < expected.length) {
				const name = expected[_g];
				++_g;
				if (actual.indexOf(name) == -1) {
					return false;
				};
			};
			return true;
		}catch (_g) {
			return false;
		};
	}

	/**
	 * Reads one own data property from an already admitted container.
	 *
	 * Arrays use this same descriptor boundary so their length and elements are
	 * never obtained through ordinary property access, which could invoke a
	 * getter or observe inconsistent Proxy `get` results.
	 */
	static readOwn(container, name) {
		try {
			let descriptor = Object.getOwnPropertyDescriptor(container, name);
			if (((descriptor) === undefined)) {
				return RpcPropertyRead.Missing;
			};
			let record = UnknownNarrow.record(descriptor);
			if (record == null || !Object.prototype.hasOwnProperty.call(record, "value")) {
				return RpcPropertyRead.Unsafe;
			};
			return RpcPropertyRead.Present(Object.prototype.hasOwnProperty.call(record, "value") ? record["value"] : undefined);
		}catch (_g) {
			return RpcPropertyRead.Unsafe;
		};
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.schema._SafeRpcRecord.SafeRpcRecord_Impl_"
	}
	get __class__() {
		return SafeRpcRecord
	}
}

//# sourceMappingURL=SafeRpcRecord.js.map
