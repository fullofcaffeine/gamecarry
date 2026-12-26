package gamecarry.desktop.renderer.library;

import genes.react.Element;
import genes.react.JSX.*;
import uihx.dom.Button;
import uihx.dom.Dialog;

typedef PluginDialogProps = {
  final open:Bool;
  final onClose:()->Void;
}

/** Explains how a game comes to the shelf, and what is not built yet. */
@:genes.reactComponent
function PluginDialog(props:PluginDialogProps):Element
  return <Dialog open={props.open} title="How games come to the shelf" onClose={props.onClose}>
    <div className="dialog-body">
      <p>GameCarry learns a game from a plugin. A plugin says where the game keeps its saves and which files matter. A plugin is a description, not a program. A few games need more than a description. For those, reviewed code ships inside GameCarry.</p>
      <dl className="facts">
        <div><dt>Today</dt><dd>Minecraft Bedrock for Windows is built in. It uses a description and reviewed code.</dd></div>
        <div><dt>Not yet</dt><dd>You cannot install a plugin, and the second game is not chosen.</dd></div>
        <div><dt>Any game</dt><dd>You can check a GameCarry backup file (.gpb) now.</dd></div>
      </dl>
      <div className="dialog-actions">
        <Button label="Close" onClick={props.onClose} />
      </div>
    </div>
  </Dialog>;
