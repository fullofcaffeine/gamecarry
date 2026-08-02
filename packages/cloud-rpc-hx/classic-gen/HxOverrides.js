import {Register} from "./genes/Register.js"

export const HxOverrides = Register.hxClasses()["HxOverrides"] =
class HxOverrides {
	static cca(s, index) {
		const x = s.charCodeAt(index);
		if (x != x) {
			return undefined;
		};
		return x;
	}
	static now() {
		return Date.now();
	}
	static get __name__() {
		return "HxOverrides"
	}
	get __class__() {
		return HxOverrides
	}
}

;((typeof(performance) != "undefined") ? typeof(performance.now) == "function" : false) ? HxOverrides.now = performance.now.bind(performance) : null

//# sourceMappingURL=HxOverrides.js.map