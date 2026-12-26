package gamecarry.storage.node;

import js.lib.Error as JsError;

/**
 * Exact TypeScript shape of a Node error, from a callback or a `...Sync` call.
 * At runtime it is an ordinary `Error`, so a `catch` must check that class.
 */
@:native("Error")
@:ts.type("NodeJS.ErrnoException")
extern class NodeJsError extends JsError {
  final code:Null<String>;
}
