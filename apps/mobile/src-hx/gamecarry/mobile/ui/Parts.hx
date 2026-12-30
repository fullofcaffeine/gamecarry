package gamecarry.mobile.ui;

import gamecarry.mobile.native.Native.Box;
import gamecarry.mobile.native.Native.BoxLook;
import gamecarry.mobile.native.Native.Direction;
import gamecarry.mobile.native.Native.Label;
import gamecarry.mobile.native.Native.LiveRegion;
import gamecarry.mobile.native.Native.Overflow;
import gamecarry.mobile.native.Native.Role;
import gamecarry.mobile.native.Native.Tap;
import gamecarry.mobile.native.Native.TextLook;
import genes.react.Element;
import genes.react.JSX.*;
import genes.react.Node;
import reactnativehx.Pressable.PressEvent;
import reactnativehx.Style.FlexAlignment;
import reactnativehx.Style.FlexJustification;
import reactnativehx.Style.FontWeight;
import reactnativehx.Style.TextAlignment;
import uihx.core.Theme.Palette;
import uihx.core.Theme.ToneColors;

enum ButtonKind {
  /** The one main action of a screen. */
  Primary;

  Outline;
  Quiet;

  /** An action that deletes. */
  Danger;
}

typedef ActionButtonProps = {
  final label:String;
  final kind:ButtonKind;
  final palette:Palette;
  final onPress:Void->Void;
  final testID:String;
  @:ts.optional final ?disabled:Bool;

  /** A screen reader says it in place of the label, for example with the name of the file. */
  @:ts.optional final ?spokenLabel:String;
}

/** A button with the touch size of Android and the ripple of Android. */
@:genes.reactComponent
function ActionButton(props:ActionButtonProps):Element {
  final palette = props.palette;
  final disabled = props.disabled == true;
  final filled = props.kind == Primary;
  final box:BoxLook = {
    alignItems: FlexAlignment.Center,
    justifyContent: FlexJustification.Center,
    minHeight: filled ? 56.0 : Look.TOUCH,
    minWidth: Look.TOUCH,
    paddingHorizontal: props.kind == Quiet ? Look.SPACE_3 : Look.SPACE_5,
    paddingVertical: Look.SPACE_3,
    borderRadius: Look.RADIUS_PILL,
    borderWidth: props.kind == Outline || props.kind == Danger ? 1.0 : 0.0,
    borderColor: props.kind == Danger ? palette.danger.text : palette.controlBorder,
    backgroundColor: filled ? palette.accent : props.kind == Danger ? palette.danger.surface : palette.surface,
    opacity: disabled ? 0.5 : 1.0
  };
  final text:TextLook = {
    color: filled ? palette.onAccent : props.kind == Danger ? palette.danger.text : props.kind == Quiet ? palette.accent : palette.text,
    fontSize: filled ? 18.0 : 16.0,
    fontWeight: FontWeight.SemiBold,
    textAlign: TextAlignment.Center
  };

  final spoken = props.spokenLabel;
  final said:String = spoken == null ? props.label : spoken;

  function pressed(_event:PressEvent):Void
    props.onPress();

  return <Tap
    accessibilityLabel={said}
    accessibilityRole={Role.Button}
    accessibilityState={{disabled: disabled}}
    android_ripple={{color: palette.border}}
    disabled={disabled}
    onPress={pressed}
    style={box}
    testID={props.testID}
  >
    <Label style={text}>{props.label}</Label>
  </Tap>;
}

enum Tone {
  /** No meaning. */
  Plain;

  /** A named check passed. */
  Proof;

  /** A good step that still waits for the person. */
  Pending;

  Failure;
}

/** A part without a name for tests gets an empty name, which Android ignores. */
private function idOf(testID:Null<String>):String
  return testID == null ? "" : testID;

private function toneColors(palette:Palette, tone:Tone):ToneColors
  return switch tone {
    case Plain: {text: palette.text, surface: palette.raised};
    case Proof: palette.success;
    case Pending: palette.warning;
    case Failure: palette.danger;
  };

typedef ChipProps = {
  final label:String;
  final tone:Tone;
  final palette:Palette;
  final testID:String;
}

/** A short status word. The word carries the meaning, and the color only helps. */
@:genes.reactComponent
function Chip(props:ChipProps):Element {
  final colors = toneColors(props.palette, props.tone);
  final box:BoxLook = {
    alignSelf: FlexAlignment.FlexStart,
    backgroundColor: colors.surface,
    borderRadius: Look.RADIUS_PILL,
    paddingHorizontal: Look.SPACE_3,
    paddingVertical: Look.SPACE_1
  };
  final text:TextLook = {color: colors.text, fontSize: 14.0, fontWeight: FontWeight.Bold};
  return <Box style={box} testID={props.testID}>
    <Label style={text}>{props.label}</Label>
  </Box>;
}

typedef CardProps = {
  final palette:Palette;
  final children:Node;
  @:ts.optional final ?tone:Tone;
  @:ts.optional final ?testID:String;

  /** In a row of cards, each card takes the same width. */
  @:ts.optional final ?grows:Bool;
}

/** A group of facts or one task, on the surface color. */
@:genes.reactComponent
function Card(props:CardProps):Element {
  final palette = props.palette;
  final tone = props.tone;
  final plain = tone == null || tone == Plain;
  final box:BoxLook = {
    backgroundColor: tone == null || plain ? palette.surface : toneColors(palette, tone).surface,
    borderColor: tone == null || plain ? palette.border : toneColors(palette, tone).text,
    borderRadius: Look.RADIUS_LARGE,
    borderWidth: 1.0,
    gap: Look.SPACE_3,
    padding: Look.SPACE_5,
    // In a row, each card gets the same width. A long word must not make one wider.
    flexGrow: props.grows == true ? 1.0 : 0.0,
    flexShrink: 1.0,
    minWidth: props.grows == true ? 0.0 : null
  };
  return <Box style={box} testID={idOf(props.testID)}>{props.children}</Box>;
}

typedef WordsProps = {
  final palette:Palette;
  final children:Node;
  @:ts.optional final ?testID:String;
}

/** The title of a screen. A screen reader can jump to it. */
@:genes.reactComponent
function Title(props:WordsProps):Element {
  final text:TextLook = {color: props.palette.text, fontSize: 26.0, lineHeight: 32.0, fontWeight: FontWeight.Bold};
  return <Label accessibilityRole={Role.Header} style={text} testID={idOf(props.testID)}>{props.children}</Label>;
}

/** The title of a card or of a part of a screen. */
@:genes.reactComponent
function Heading(props:WordsProps):Element {
  final text:TextLook = {color: props.palette.text, fontSize: 19.0, lineHeight: 26.0, fontWeight: FontWeight.SemiBold};
  return <Label accessibilityRole={Role.Header} style={text} testID={idOf(props.testID)}>{props.children}</Label>;
}

@:genes.reactComponent
function Body(props:WordsProps):Element {
  final text:TextLook = {color: props.palette.text, fontSize: 16.0, lineHeight: 24.0};
  return <Label style={text} testID={idOf(props.testID)}>{props.children}</Label>;
}

/** A text that helps, and that is not the main fact. */
@:genes.reactComponent
function Hint(props:WordsProps):Element {
  final text:TextLook = {color: props.palette.mutedText, fontSize: 15.0, lineHeight: 22.0};
  return <Label style={text} testID={idOf(props.testID)}>{props.children}</Label>;
}

typedef ProgressProps = {
  /** 0 to 100. */
  final percent:Int;

  final label:String;
  final palette:Palette;
}

/**
 * A bar and a number for long work.
 *
 * The bar does not move by itself, so it needs no setting for less motion. A
 * screen reader gets the number as the value of a progress bar.
 */
@:genes.reactComponent
function Progress(props:ProgressProps):Element {
  final palette = props.palette;
  final track:BoxLook = {
    backgroundColor: palette.raised,
    borderColor: palette.controlBorder,
    borderRadius: Look.RADIUS_PILL,
    borderWidth: 1.0,
    flexDirection: Direction.Row,
    height: 14.0,
    overflow: Overflow.Hidden
  };
  final done:BoxLook = {backgroundColor: palette.accent, flex: props.percent};
  final rest:BoxLook = {flex: 100 - props.percent};
  final number:TextLook = {color: palette.text, fontSize: 32.0, lineHeight: 40.0, fontWeight: FontWeight.Bold};
  return <Box style={{gap: Look.SPACE_2}}>
    <Label style={number} testID="progress-percent">{props.percent}%</Label>
    <Box
      accessible={true}
      accessibilityLabel={props.label}
      accessibilityRole={Role.ProgressBar}
      accessibilityValue={{min: 0, max: 100, now: props.percent}}
      style={track}
      testID="progress-bar"
    >
      <Box style={done} />
      <Box style={rest} />
    </Box>
  </Box>;
}

typedef MessageProps = {
  final text:String;
  final palette:Palette;
  final testID:String;
  final tone:Tone;
}

/** One short message about the last action. A screen reader says it when it comes. */
@:genes.reactComponent
function Message(props:MessageProps):Element {
  final palette = props.palette;
  final colors = toneColors(palette, props.tone);
  final box:BoxLook = {backgroundColor: colors.surface, borderRadius: Look.RADIUS_MEDIUM, padding: Look.SPACE_4};
  final text:TextLook = {color: colors.text, fontSize: 16.0, lineHeight: 24.0};
  return <Box accessibilityLiveRegion={LiveRegion.Polite} style={box} testID={props.testID}>
    <Label style={text}>{props.text}</Label>
  </Box>;
}
