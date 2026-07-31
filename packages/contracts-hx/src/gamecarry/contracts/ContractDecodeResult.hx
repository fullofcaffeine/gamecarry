package gamecarry.contracts;

enum ContractDecodeResult<T> {
  Decoded(value:T);
  Rejected(error:ContractDecodeError);
}
