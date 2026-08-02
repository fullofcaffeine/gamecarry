import {Register} from "./genes/Register.js"

export class HxOverrides {
	static cca(s: string, index: number): number | null {
		const x: number | null = s.charCodeAt(index);
		if (x != x) {
			return null;
		};
		return x;
	}
	static now(): number {
		return Date.now();
	}
	static get __name__(): string {
		return "HxOverrides"
	}
	get __class__(): Function {
		return HxOverrides
	}
}
Register.setHxClass("HxOverrides", HxOverrides);

;((typeof(performance) != "undefined") ? typeof(performance.now) == "function" : false) ? HxOverrides.now = performance.now.bind(performance) : null

//# sourceMappingURL=HxOverrides.ts.map