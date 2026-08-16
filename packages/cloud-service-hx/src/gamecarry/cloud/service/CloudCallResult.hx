package gamecarry.cloud.service;

import gamecarry.contracts.cloud.RpcApplicationError;

/** A product call result that keeps cancellation separate from failure. */
enum CloudCallResult<Value> {
  Succeeded(value:Value);
  Failed(error:RpcApplicationError);
  Cancelled;
}
