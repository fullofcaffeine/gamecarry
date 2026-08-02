import {Register} from "../Register.js"

export class Undefinable {

	/**
	 * Produces JavaScript `undefined` for optional host values.
	 */
	static absent<T>(): T | undefined {
		return undefined;
	}

	/**
	 * Tests exact JavaScript `undefined` without conflating it with `null`.
	 *
	 * Why: JavaScript and TypeScript default parameters run for omission or
	 * `undefined`, but not for an explicit `null`. Haxe's ordinary `value == null`
	 * comparison intentionally treats both host values alike on JavaScript, so a
	 * migration/codegen boundary needs the stricter identity test.
	 *
	 * What: accepts a normal Haxe-nullable value as well as an
	 * `Undefinable<T>` and returns true only for the raw host `undefined` value.
	 *
	 * How: Haxe types `js.Lib.undefined` through its ordinary `null` sentinel, so
	 * `js.Syntax.strictEq(value, js.Lib.undefined)` would incorrectly emit
	 * `value === null`. The one unavoidable target operation is contained here.
	 * `js.Syntax.code` accepts arguments as non-null `Any`, so the statement-local
	 * escape covers only that extern mismatch. Both Genes profiles still inline
	 * this helper to `value === undefined`, and callers remain typed.
	 */
	static isAbsent<T>(value: T | null): boolean {
		return (value) === undefined;
	}

	/**
	 * Converts a Haxe-nullable host value into a real undefined union.
	 */
	static fromNullable<T>(value: T | null): T | undefined {
		if (value == null) {
			return undefined;
		} else {
			return value;
		};
	}

	/**
	 * Converts JavaScript `undefined` absence into Haxe `null`.
	 *
	 * Why: this abstract is stored as `Null<T>` while Haxe types the program, but
	 * genes-ts deliberately projects it as `T | undefined`. Writing ordinary
	 * Haxe `this ?? null` here makes Haxe introduce a `Null<T>` temporary, which
	 * is the wrong TypeScript representation and rejects an actual `undefined`.
	 *
	 * How: preserve the target nullish-coalescing operator at this one interop
	 * boundary. Haxe's `js.Syntax.code` extern accepts arguments as non-null
	 * `Any`, so the statement-local escape covers only that extern mismatch; the
	 * declared `Null<T>` result immediately returns to normal typed Haxe code.
	 */
	static orNull<T>(this1: T | null): T | null {
		return this1 ?? null;
	}

	/**
	 * Narrows a value after the caller has proved it is not `undefined`.
	 *
	 * Why: Haxe cannot express TypeScript's control-flow narrowing for a generic
	 * `T | undefined` abstract. Default-parameter lowering performs the exact
	 * `isAbsent` check and assignment first, then needs the original `T` for the
	 * translated function body.
	 *
	 * What: returns the same runtime value with its `T` view. Calling this before
	 * an exact absence check is a contract violation; it performs no fallback or
	 * coercion.
	 *
	 * How: the active TypeScript profile retains one compiler-owned typed
	 * marker, then replaces it with an assertion to the exact instantiated `T`.
	 * Classic Genes and standard Haxe JavaScript emit the operand unchanged.
	 * This distinction matters for `Undefinable<Null<T>>`: a postfix `!` alone
	 * would incorrectly erase the nested `null` from the static type, so the
	 * TypeScript emitter follows it with an assertion to the exact `T`.
	 */
	static assumePresent<T>(this1: T | null): T {
		return ((this1)! as T);
	}
	static get __name__(): string {
		return "genes.ts._Undefinable.Undefinable_Impl_"
	}
	get __class__(): Function {
		return Undefinable
	}
}
Register.setHxClass("genes.ts._Undefinable.Undefinable", Undefinable);

//# sourceMappingURL=Undefinable.ts.map