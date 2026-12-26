package gamecarry.desktop.renderer.shell;

import js.Browser;

/** The few things that the shell asks of the page outside React. */
class Page {
  public static function setTitle(title:String):Void
    Browser.document.title = title;

  /** Moves the keyboard focus to one element, if the page has it. */
  public static function focus(id:String):Void {
    final target:Null<js.html.Element> = Browser.document.getElementById(id);
    if (target != null)
      target.focus();
  }

  /** A modal dialog uses Escape to close itself. */
  public static function hasOpenDialog():Bool
    return Browser.document.querySelector("dialog[open]") != null;

  /** Listens for a key anywhere in the window. Call the result to stop. */
  public static function onKeyDown(listener:js.html.KeyboardEvent->Void):Void->Void {
    Browser.document.addEventListener("keydown", listener);
    return () -> Browser.document.removeEventListener("keydown", listener);
  }
}
