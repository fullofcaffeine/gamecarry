package gamecarry.storage.node;

import js.lib.Error as JsError;

/** Exact TypeScript shape used by Node's error-first callbacks. */
@:ts.type("NodeJS.ErrnoException")
extern class NodeJsError extends JsError {
  final code:Null<String>;
}
