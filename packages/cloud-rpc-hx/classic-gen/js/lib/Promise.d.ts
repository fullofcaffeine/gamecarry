
export type ThenableStruct<T> = {
	then: <TOut>(onFulfilled: ((arg0: T) => any) | null, onRejected?: ((arg0: any) => any)) => ThenableStruct<TOut>
}

export type PromiseSettleOutcome<T> = {
	reason?: any | null,
	status: string,
	value?: T | null
}

//# sourceMappingURL=Promise.d.ts.map
