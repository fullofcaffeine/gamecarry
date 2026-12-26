package gamecarry.mobile;

import expohx.document.DocumentTypes.DocumentSelectionResult;
import expohx.document.ExpoDocuments.official;
import gamecarry.mobile.handoff.MobileHandoffWorkflow;
import gamecarry.mobile.handoff.MobileHandoffWorkflow.MobileHandoffEvent;
import gamecarry.mobile.handoff.MobileHandoffWorkflow.MobileHandoffState;
import gamecarry.mobile.handoff.MobileHandoffWorkflow.SelectionOutcome;
import genes.react.Element;
import genes.react.JSX.*;
import genes.react.React.useRef;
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
 * The screen selects one app-local backup copy. Selection is not verification
 * and does not start a platform import.
 */
@:genes.reactComponent
function App():Element {
  final handoff = useState(MobileHandoffWorkflow.initial());
  final operationSequence = useRef(0);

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

  function selectBackup(_event:PressEvent):Void {
    final previousId = operationSequence.current;
    final operationId = previousId == null ? 1 : previousId + 1;
    operationSequence.current = operationId;
    handoff.update(current -> MobileHandoffWorkflow.reduce(
      current,
      BeginSelection(operationId)
    ));
    official().select({
      mimeTypes: ["application/octet-stream", "application/zip"],
      maximumBytes: 9007199254740991.0
    }).then(result -> {
      final outcome:SelectionOutcome = switch result {
        case Selected(selected):
          SelectionSucceeded({
            name: selected.name,
            sizeBytes: selected.sizeBytes
          });
        case Cancelled: SelectionCancelled;
        case Invalid(_): SelectionRejected;
        case NativeFailure(_): SelectionUnavailable;
      };
      handoff.update(current -> MobileHandoffWorkflow.reduce(
        current,
        FinishSelection(operationId, outcome)
      ));
    });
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
      accessibilityLabel="Choose a GameCarry backup"
      accessibilityRole={AccessibilityRole.Button}
      onPress={selectBackup}
      style={styles.action}
      testID="choose-backup"
    >
      <NativeText style={styles.actionLabel}>Choose a backup</NativeText>
    </NativePressable>
    <NativeText accessibilityRole={AccessibilityRole.Text} style={styles.status}>
      {MobileHandoffWorkflow.message(handoff.value)}
    </NativeText>
  </NativeView>;
}
