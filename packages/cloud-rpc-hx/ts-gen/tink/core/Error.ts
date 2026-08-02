import {Register} from "../../genes/Register.js"
import type {PosInfos} from "../../haxe/PosInfos.js"
import type {Any} from "./Any.js"
import type {StackItem} from "../../haxe/CallStack.js"

export type Pos = PosInfos

export type Error = TypedError<Any>

export class TypedError<T> extends Register.inherits() {
	constructor(code: number | null, message: string, pos: Pos | null = null) {
		super(code, message, pos);
	}
	declare message: string;
	declare code: number;
	declare pos: Pos | null;
	declare callStack: StackItem[];
	declare exceptionStack: StackItem[];
	[Register.new](...args: never[]): void;
	[Register.new](code: number | null, message: string, pos: Pos | null = null): void {
		if (code == null) {
			code = 500;
		};
		this.code = Register.unsafeCast<number>(code);
		this.message = message;
		this.pos = pos;
		this.exceptionStack = [];
		this.callStack = [];
	}
	printPos(): string {
		return (this.pos!).className + "." + (this.pos!).methodName + ":" + (this.pos!).lineNumber;
	}
	toString(): string {
		let ret: string = "Error#" + this.code + ": " + this.message;
		if (this.pos != null) {
			ret += " @ " + this.printPos();
		};
		return ret;
	}
	static get __name__(): string {
		return "tink.core.TypedError"
	}
	get __class__(): Function {
		return TypedError
	}
}
Register.setHxClass("tink.core.TypedError", TypedError);

Register.seedProtoField(TypedError, "message");

Register.seedProtoField(TypedError, "code");

Register.seedProtoField(TypedError, "pos");

Register.seedProtoField(TypedError, "callStack");

Register.seedProtoField(TypedError, "exceptionStack");

//# sourceMappingURL=Error.ts.map