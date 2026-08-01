package gamecarry.landing;

import genes.react.Element;
import genes.react.JSX.*;
import genes.react.MouseEvent;
import genes.react.React.useState;

/** The only client-hydrated part of the initial landing page. */
@:jsx_inline_markup
class PlatformChooser {
  @:genes.reactComponent
  public static function Component():Element {
    final platformState = useState("Desktop");
    final selected = platformState.value;

    function chooseDesktop(_event:MouseEvent<js.html.Element>):Void {
      platformState.update(_previous -> "Desktop");
    }

    function chooseMobile(_event:MouseEvent<js.html.Element>):Void {
      platformState.update(_previous -> "Mobile");
    }

    final detail = selected == "Desktop"
      ? "Create, verify, restore, and move full archives from the local workspace."
      : "Receive a handoff, inspect its proof, and confirm it on the device you carry.";

    return <div className="platform-chooser">
      <div className="platform-tabs" role="group" aria-label="Choose a GameCarry surface">
        <button
          className={selected == "Desktop" ? "platform-tab is-selected" : "platform-tab"}
          type="button"
          aria-pressed={selected == "Desktop"}
          onClick={chooseDesktop}
        >Desktop</button>
        <button
          className={selected == "Mobile" ? "platform-tab is-selected" : "platform-tab"}
          type="button"
          aria-pressed={selected == "Mobile"}
          onClick={chooseMobile}
        >Mobile</button>
      </div>
      <p className="platform-result" role="status">
        <strong>{selected}</strong><span>{detail}</span>
      </p>
    </div>;
  }
}
