package reactnativehx;

import genes.react.Node;
import reactnativehx.Accessibility.AccessibilityRole;
import reactnativehx.Style.ViewStyle;

/** Exact native event delivered to one React Native press callback. */
@:ts.type("import('react-native').GestureResponderEvent")
extern class PressEvent {}

/** Exact property subset shared with React Native's `Pressable`. */
@:genes.compilerInternal
@:genes.semanticOnly
typedef PressableProps = {
  @:ts.optional
  final ?accessibilityLabel:String;

  @:ts.optional
  final ?accessibilityRole:AccessibilityRole;

  @:ts.optional
  final ?children:Node;

  @:ts.optional
  final ?disabled:Bool;

  @:ts.optional
  final ?onPress:PressEvent->Void;

  @:ts.optional
  final ?style:ViewStyle;

  @:ts.optional
  final ?testID:String;
}

/** Direct named React Native component import with no wrapper runtime. */
@:jsRequire("react-native", "Pressable")
@:genes.jsxComponentProps("reactnativehx.Pressable.PressableProps")
extern class Pressable {}
