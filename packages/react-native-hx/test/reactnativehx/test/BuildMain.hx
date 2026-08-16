package reactnativehx.test;

import genes.react.Element;
import genes.react.JSX.*;
import reactnativehx.Accessibility.AccessibilityRole;
import reactnativehx.Pressable in NativePressable;
import reactnativehx.Pressable.PressEvent;
import reactnativehx.Style.FlexAlignment;
import reactnativehx.Style.FlexJustification;
import reactnativehx.Style.FontWeight;
import reactnativehx.Style.TextAlignment;
import reactnativehx.Style.TextStyle;
import reactnativehx.Style.ViewStyle;
import reactnativehx.StyleSheet;
import reactnativehx.Text in NativeText;
import reactnativehx.View in NativeView;

typedef ProofStyles = {
  var action:ViewStyle;
  var label:TextStyle;
  var screen:ViewStyle;
}

class BuildMain {
  static function main():Void {
    final tree = <ProofScreen />;
    if (tree == null)
      throw "React Native proof must create an element";
  }
}

@:genes.reactComponent
function ProofScreen():Element {
  final action:ViewStyle = {
    alignItems: FlexAlignment.Center,
    borderColor: "#8bd5ff",
    borderRadius: 12.0,
    borderWidth: 1.0,
    paddingHorizontal: 20.0,
    paddingVertical: 12.0
  };
  final label:TextStyle = {
    color: "#f7f9fb",
    fontSize: 18.0,
    fontWeight: FontWeight.Bold,
    textAlign: TextAlignment.Center
  };
  final screen:ViewStyle = {
    alignItems: FlexAlignment.Center,
    backgroundColor: "#0b1118",
    flex: 1.0,
    gap: 16.0,
    justifyContent: FlexJustification.Center,
    padding: 32.0
  };
  final styles:ProofStyles = StyleSheet.create({
    action: action,
    label: label,
    screen: screen
  });

  function inspect(_event:PressEvent):Void {}

  return <NativeView style={styles.screen} testID="proof-screen">
    <NativeText accessibilityRole={AccessibilityRole.Header} style={styles.label}>
      Neutral React Native proof
    </NativeText>
    <NativePressable
      accessibilityLabel="Inspect the selected archive"
      accessibilityRole={AccessibilityRole.Button}
      onPress={inspect}
      style={styles.action}
      testID="inspect-action"
    >
      <NativeText>Inspect archive</NativeText>
    </NativePressable>
  </NativeView>;
}
