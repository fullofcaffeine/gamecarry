
/**
 * The EReg class represents regular expressions.
 *
 * While basic usage and patterns consistently work across platforms, some more
 * complex operations may yield different results. This is a necessary trade-
 * off to retain a certain level of performance.
 *
 * EReg instances can be created by calling the constructor, or with the
 * special syntax `~/pattern/modifier`
 *
 * EReg instances maintain an internal state, which is affected by several of
 * its methods.
 *
 * A detailed explanation of the supported operations is available at
 * <https://haxe.org/manual/std-regex.html>
 */
export declare class EReg {

	/**
	 * Creates a new regular expression with pattern `r` and modifiers `opt`.
	 *
	 * This is equivalent to the shorthand syntax `~/r/opt`
	 *
	 * If `r` or `opt` are null, the result is unspecified.
	 */
	constructor(r: string, opt: string)

	/**
	 * Tells if `this` regular expression matches String `s`.
	 *
	 * This method modifies the internal state.
	 *
	 * If `s` is `null`, the result is unspecified.
	 */
	match(s: string): boolean

	/**
	 * Returns the matched sub-group `n` of `this` EReg.
	 *
	 * This method should only be called after `this.match` or
	 * `this.matchSub`, and then operates on the String of that operation.
	 *
	 * The index `n` corresponds to the n-th set of parentheses in the pattern
	 * of `this` EReg. If no such sub-group exists, the result is unspecified.
	 *
	 * If `n` equals 0, the whole matched substring is returned.
	 */
	matched(n: number): string
}

//# sourceMappingURL=EReg.d.ts.map
