package reactnativehx;

import genes.react.Node;
import reactnativehx.Accessibility.AccessibilityRole;
import reactnativehx.Style.ViewStyle;

/** Exact property subset shared with React Native's `View`. */
@:genes.compilerInternal
@:genes.semanticOnly
typedef ViewProps = {
  @:ts.optional
  final ?accessibilityLabel:String;

  @:ts.optional
  final ?accessibilityRole:AccessibilityRole;

  @:ts.optional
  final ?children:Node;

  @:ts.optional
  final ?style:ViewStyle;

  @:ts.optional
  final ?testID:String;
}

/** Direct named React Native component import with no wrapper runtime. */
@:jsRequire("react-native", "View")
@:genes.jsxComponentProps("reactnativehx.View.ViewProps")
extern class View {}
