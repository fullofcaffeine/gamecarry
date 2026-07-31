package gamecarry.reactproof;

import genes.react.Element;
import genes.react.MouseEvent;

/**
 * The exact Radix Slot surface used by this proof.
 *
 * `localName` and TypeScript's upstream declarations remain authoritative at
 * runtime. This Haxe record gives HXX enough information to reject misspelled
 * properties, a wrongly typed click handler, or more than one child before
 * Genes emits TSX.
 */
typedef SlotProps = {
  @:ts.optional
  final ?className:String;
  @:ts.optional
  final ?onClick:MouseEvent<js.html.Element>->Void;
  final children:Element;
}

/** Direct named npm import; no Haxe or JavaScript wrapper is generated. */
@:jsRequire("@radix-ui/react-slot", "Slot")
@:genes.jsxComponentProps("gamecarry.reactproof.Slot.SlotProps")
extern class Slot {}
