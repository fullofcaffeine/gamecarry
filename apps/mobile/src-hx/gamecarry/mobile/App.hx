package gamecarry.mobile;

import genes.react.Element;
import genes.react.JSX.*;
import genes.react.React.useState;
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

typedef MobileStyles = {
  var action:ViewStyle;
  var actionLabel:TextStyle;
  var body:TextStyle;
  var card:ViewStyle;
  var cardBody:TextStyle;
  var cardTitle:TextStyle;
  var eyebrow:TextStyle;
  var screen:ViewStyle;
  var status:TextStyle;
  var title:TextStyle;
}

/**
 * First native mobile handoff screen.
 *
 * The screen explains truthful current capability. The button changes only
 * local guidance; it does not claim that a file picker or import has run.
 */
@:genes.reactComponent
function App():Element {
  final guidance = useState("No backup selected.");

  final action:ViewStyle = {
    alignItems: FlexAlignment.Center,
    backgroundColor: "#62d9c3",
    borderRadius: 14.0,
    paddingHorizontal: 22.0,
    paddingVertical: 15.0
  };
  final actionLabel:TextStyle = {
    color: "#07120f",
    fontSize: 17.0,
    fontWeight: FontWeight.Bold,
    textAlign: TextAlignment.Center
  };
  final body:TextStyle = {
    color: "#a9b4c2",
    fontSize: 17.0,
    lineHeight: 25.0,
    textAlign: TextAlignment.Center
  };
  final card:ViewStyle = {
    backgroundColor: "#111b26",
    borderColor: "#26384a",
    borderRadius: 18.0,
    borderWidth: 1.0,
    gap: 8.0,
    padding: 20.0
  };
  final cardBody:TextStyle = {
    color: "#a9b4c2",
    fontSize: 15.0,
    lineHeight: 22.0
  };
  final cardTitle:TextStyle = {
    color: "#f7f9fb",
    fontSize: 18.0,
    fontWeight: FontWeight.SemiBold
  };
  final eyebrow:TextStyle = {
    color: "#62d9c3",
    fontSize: 13.0,
    fontWeight: FontWeight.Bold,
    textAlign: TextAlignment.Center
  };
  final screen:ViewStyle = {
    alignItems: FlexAlignment.Stretch,
    backgroundColor: "#0b1118",
    flex: 1.0,
    gap: 18.0,
    justifyContent: FlexJustification.Center,
    padding: 28.0
  };
  final status:TextStyle = {
    color: "#8bd5ff",
    fontSize: 15.0,
    fontWeight: FontWeight.SemiBold,
    textAlign: TextAlignment.Center
  };
  final title:TextStyle = {
    color: "#f7f9fb",
    fontSize: 32.0,
    fontWeight: FontWeight.Bold,
    lineHeight: 38.0,
    textAlign: TextAlignment.Center
  };
  final styles:MobileStyles = StyleSheet.create({
    action: action,
    actionLabel: actionLabel,
    body: body,
    card: card,
    cardBody: cardBody,
    cardTitle: cardTitle,
    eyebrow: eyebrow,
    screen: screen,
    status: status,
    title: title
  });

  function explainHandoff(_event:PressEvent):Void {
    guidance.set("Choose a backup, verify it, then confirm the platform import.");
  }

  return <NativeView style={styles.screen} testID="mobile-handoff-screen">
    <NativeText style={styles.eyebrow}>GAMECARRY · DEVICE HANDOFF</NativeText>
    <NativeText
      accessibilityRole={AccessibilityRole.Header}
      style={styles.title}
    >
      Carry a verified backup with you.
    </NativeText>
    <NativeText style={styles.body}>
      Open a desktop-created .gpb backup. GameCarry will verify it before the
      platform import flow starts.
    </NativeText>
    <NativeView style={styles.card}>
      <NativeText style={styles.cardTitle}>What the phone can do</NativeText>
      <NativeText style={styles.cardBody}>
        Inspect the backup, verify its receipt, and hand supported files to the
        operating system. The phone does not scan desktop game folders.
      </NativeText>
    </NativeView>
    <NativePressable
      accessibilityLabel="Explain the mobile backup handoff"
      accessibilityRole={AccessibilityRole.Button}
      onPress={explainHandoff}
      style={styles.action}
      testID="explain-handoff"
    >
      <NativeText style={styles.actionLabel}>How handoff works</NativeText>
    </NativePressable>
    <NativeText accessibilityRole={AccessibilityRole.Text} style={styles.status}>
      {guidance.value}
    </NativeText>
  </NativeView>;
}
