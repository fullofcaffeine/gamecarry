package reactnativehx;

import genes.react.Node;
import reactnativehx.Accessibility.AccessibilityRole;
import reactnativehx.Style.TextStyle;

/** Exact property subset shared with React Native's `Text`. */
@:genes.compilerInternal
@:genes.semanticOnly
typedef TextProps = {
  @:ts.optional
  final ?accessibilityLabel:String;

  @:ts.optional
  final ?accessibilityRole:AccessibilityRole;

  @:ts.optional
  final ?children:Node;

  @:ts.optional
  final ?style:TextStyle;

  @:ts.optional
  final ?testID:String;
}

/** Direct named React Native component import with no wrapper runtime. */
@:jsRequire("react-native", "Text")
@:genes.jsxComponentProps("reactnativehx.Text.TextProps")
extern class Text {}
