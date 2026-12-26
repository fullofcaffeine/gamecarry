
/**
 * Exact scalar and record rules shared by the explicit cloud schemas.
 */
export declare class RpcSchemaSupport {
	static record(value: unknown, path: string): Readonly<Record<string, unknown>>
	static required(object: Readonly<Record<string, unknown>>, name: string, path: string): unknown
	static nullableString(object: Readonly<Record<string, unknown>>, name: string, path: string, maximumLength: number): string | null
	static boundedString(value: unknown, path: string, maximumLength: number): string
	static identifier(value: unknown, path: string): string
	static digest(value: unknown, path: string): string
	static decimalBytes(value: unknown, path: string): string
	static idempotencyKey(value: unknown, path: string): string
	static utcTimestamp(value: unknown, path: string): string
	static intRange(object: Readonly<Record<string, unknown>>, name: string, path: string, minimum: number, maximum: number): number
	static bool(object: Readonly<Record<string, unknown>>, name: string, path: string): boolean
	static array(object: Readonly<Record<string, unknown>>, name: string, path: string, maximumLength: number): unknown[]
	static exactString(object: Readonly<Record<string, unknown>>, name: string, path: string, expected: string): string
	static reject<T>(code: string, path: string, message: string): T
}

//# sourceMappingURL=RpcSchemaSupport.d.ts.map
