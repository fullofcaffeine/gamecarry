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

  /**
   * True when the keyboard focus is on nothing that a person can use: on the
   * page itself, or on a control that became disabled.
   *
   * A browser drops the focus when the focused button becomes disabled.
   */
  public static function focusIsLost():Bool
    return Browser.document.querySelector(":focus:not(:disabled)") == null;

  /**
   * Moves the focus to the first button that matches and is not disabled.
   * `selectors` are in order of preference.
   */
  public static function focusFirstEnabledButton(selectors:Array<String>):Void {
    for (selector in selectors)
      for (index in 0...Browser.document.getElementsByTagName("button").length) {
        final button:Null<js.html.Element> = Browser.document.getElementsByTagName("button").item(index);
        if (button != null && button.matches(selector) && !button.matches(":disabled")) {
          button.focus();
          return;
        }
      }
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
