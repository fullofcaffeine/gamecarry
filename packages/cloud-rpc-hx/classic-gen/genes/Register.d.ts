import {Iterator} from "../StdTypes.js"

export declare class Register {
	static $global: typeof globalThis & { [key: string]: unknown }

	/**
	 * Get (or lazily create) a named registry object on `globalThis`.
	 *
	 * This function is intentionally dynamic: the returned object is used for
	 * heterogeneous registries like `$hxClasses` and `$hxEnums`.
	 */
	static global(name: string): HxRegistry

	/**
	 * Register a runtime type in the `$hxClasses` global registry.
	 *
	 * This is used by genes-ts output to keep Haxe/Genes reflection compatible
	 * without emitting `(… as any)[…] = …` patterns into every generated module.
	 */
	static setHxClass(id: string, value: Function): void

	/**
	 * Register a runtime enum in the `$hxEnums` global registry.
	 *
	 * This registry is used by `Type.resolveEnum(...)` and parts of the Haxe JS
	 * runtime (e.g. `js.Boot.__string_rec`) to map enum names to their values.
	 */
	static setHxEnum(id: string, value: Function): void

	/**
	 * Typed view of the `$hxClasses` registry (reflection).
	 *
	 * This keeps `Type.resolveClass(...)` and related code typed in generated TS
	 * without leaking `unknown` into user modules.
	 */
	static hxClasses(): HxClasses

	/**
	 * Typed view of the `$hxEnums` registry (reflection).
	 *
	 * This keeps enum reflection code typed in generated TS without leaking
	 * `unknown` into user modules.
	 */
	static hxEnums(): HxEnums

	/**
	 * Ensure an instance field exists on a class prototype for reflection
	 * (`Type.getInstanceFields`, etc) without forcing a TS `any` cast.
	 *
	 * We intentionally set a `null` value (not `undefined`) to match Genes' legacy
	 * behavior for uninitialized fields.
	 */
	static seedProtoField(cls: Function, name: string): void

	/**
	 * Unsafe type assertion helper.
	 *
	 * This is used by the TS emitter to keep `any` out of user modules when:
	 * - metadata forces a TS type override (`@:genes.type`, `@:genes.returnType`)
	 * - Haxe semantics rely on "impossible" states under TS types (e.g. some JS
	 *   APIs return `undefined` but Haxe models `null`)
	 *
	 * It intentionally centralizes the unsafety inside the runtime boundary.
	 */
	static unsafeCast<T>(value: any): T
	static createStatic<T>(obj: {
	}, name: string, get: ((() => T)) | null): void

	/**
	 * NOTE: This function is intentionally typed as `any` in generated TS.
	 *
	 * In JS/Genes, dynamic field access to `.iterator` may refer to either:
	 * - the Haxe/Genes iterator function (callable), OR
	 * - an arbitrary user field value (non-callable), e.g. `{ iterator: 0 }`.
	 *
	 * Returning `any` preserves Genes semantics for dynamic field access while
	 * keeping the unsafety confined to the runtime boundary.
	 */
	static iterator<T>(a: Array<T> | { iterator: () => Iterator<T> } | { keys: () => Iterator<any>; get: (k: any) => T | null }): any
	static getIterator<T>(a: Array<T> | { iterator: () => Iterator<T> } | { keys: () => Iterator<any>; get: (k: any) => T | null }): Iterator<T>

	/**
	 * Create a "synthetic" subclass constructor at runtime.
	 *
	 * genes-ts uses this to preserve Genes/Haxe JS inheritance semantics while
	 * breaking module cycles. The return type is a broad constructor shape because
	 * TS cannot express the precise constructor signature of the dynamically-computed
	 * superclass.
	 *
	 * Why not just return `any`? TypeScript declaration emit looks at classes such
	 * as `class Child extends Register.extend(parent)` and synthesizes a helper
	 * declaration like `declare const Child_base: ...` in the public `.d.ts`. If
	 * this helper returns `any`, that public declaration becomes `Child_base: any`
	 * and downstream users lose type safety before they even touch their own code.
	 *
	 * `new (...args: unknown[]) => {}` is intentionally broad: it says "this is
	 * some constructor" without claiming we know its exact parameters or instance
	 * fields. That is enough for `extends`, avoids a leaked `any`, and keeps the
	 * one unavoidable assertion contained in this runtime helper.
	 */
	static extend(superClass: any): new (...args: unknown[]) => {}

	/**
	 * Return a base class for `extends` that supports deferred resolution.
	 *
	 * This is a core part of Genes' cycle handling. The return type is a broad
	 * constructor shape because the actual superclass can be resolved lazily and
	 * may have an arbitrary constructor signature.
	 *
	 * The important part is the generated `.d.ts` surface: TypeScript creates
	 * intermediate declarations for dynamic `extends` expressions. If this
	 * function is typed as `any`, those intermediates leak into published
	 * declarations as `declare const *_base: any`. Returning the broad constructor
	 * type instead tells TypeScript "this value is constructable" while still
	 * forcing every real use site to prove anything more specific.
	 */
	static inherits(resolve?: any | null, defer?: boolean): new (...args: unknown[]) => {}

	/**
	 * Returns the stable Haxe-JavaScript closure for one receiver/method pair.
	 *
	 * Why: reading an instance method as a value must preserve `this`, and
	 * repeated reads must return the same closure for Haxe identity semantics.
	 *
	 * What: `null` methods remain `null`; the same receiver and callable reuse
	 * one closure; a different receiver or callable receives a different one.
	 *
	 * How: the Haxe JS protocol attaches a numeric `__id__` to the callable and
	 * an `hx__closures__` cache to the receiver. Those hidden mutable properties
	 * are not part of the user's nominal Haxe types, so this helper deliberately
	 * remains a contained dynamic runtime boundary. The emitters recover the
	 * precise callable type at user-module assignments and calls. Direct uses
	 * require a mutable, extensible object receiver; primitives and frozen host
	 * objects are outside this internal helper's supported contract.
	 */
	static bind(o: any, m: any): any | null
}

/**
 * genes-ts runtime registry type.
 *
 * The values are intentionally `unknown`: these registries store heterogeneous
 * values (classes, enums, internal helpers) and are populated dynamically at
 * runtime. Using `unknown` avoids leaking `any` into user modules.
 */
export type HxRegistry = {[key: string]: unknown}

/**
 * `$hxClasses` registry: `Type.resolveClass(...)` and friends.
 */
export type HxClasses = {[key: string]: Function}

/**
 * Minimal runtime shape for Haxe enum values stored in `$hxEnums`.
 *
 * We only type what the runtime reflection code actually uses today.
 */
export type HxEnumInfo = { __constructs__: Array<{ _hx_name: string }> }

/**
 * `$hxEnums` registry: `Type.resolveEnum(...)` and friends.
 */
export type HxEnums = {[key: string]: HxEnumInfo}

export declare class ArrayIterator<T> {
	constructor(array: T[])
	hasNext(): boolean
	next(): T
}

//# sourceMappingURL=Register.d.ts.map
