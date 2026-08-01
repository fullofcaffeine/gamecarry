import {Register} from "../Register.js"

export class Unknown {

	/**
	 * Marks a value acquired at an interop/runtime boundary as untrusted.
	 */
	static fromBoundary<T>(value: T): unknown {
		return value;
	}
	static get __name__(): string {
		return "genes.ts._Unknown.Unknown_Impl_"
	}
	get __class__(): Function {
		return Unknown
	}
}
Register.setHxClass("genes.ts._Unknown.Unknown", Unknown);

//# sourceMappingURL=Unknown.ts.map