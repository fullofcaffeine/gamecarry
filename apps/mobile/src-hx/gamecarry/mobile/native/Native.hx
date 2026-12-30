package gamecarry.mobile.native;

import genes.react.Element;
import genes.react.Node;
import js.lib.Promise;
import reactnativehx.Pressable.PressEvent;
import reactnativehx.Style.FlexAlignment;
import reactnativehx.Style.FlexJustification;
import reactnativehx.Style.FontWeight;
import reactnativehx.Style.TextAlignment;

/*
 * Thin types for parts of React Native that `react-native-hx` 0.6.1 does not
 * have. Each one names an official export and adds no runtime code. They are
 * candidates for that library when a second application needs them.
 */

@:ts.type("'row' | 'column'")
enum abstract Direction(String) to String {
  final Row = "row";
  final Column = "column";
}

@:ts.type("'wrap' | 'nowrap'")
enum abstract Wrap(String) to String {
  final Wrap = "wrap";
  final NoWrap = "nowrap";
}

@:ts.type("'hidden' | 'visible'")
enum abstract Overflow(String) to String {
  final Hidden = "hidden";
  final Visible = "visible";
}

/** The style of a box. Each field is a field of React Native's `ViewStyle`. */
typedef BoxLook = {
  @:ts.optional final ?alignItems:FlexAlignment;
  @:ts.optional final ?alignSelf:FlexAlignment;
  @:ts.optional final ?backgroundColor:String;
  @:ts.optional final ?borderColor:String;
  @:ts.optional final ?borderRadius:Float;
  @:ts.optional final ?borderWidth:Float;
  @:ts.optional final ?flex:Float;
  @:ts.optional final ?flexDirection:Direction;
  @:ts.optional final ?flexGrow:Float;
  @:ts.optional final ?flexShrink:Float;
  @:ts.optional final ?flexWrap:Wrap;
  @:ts.optional final ?gap:Float;
  @:ts.optional final ?height:Float;
  @:ts.optional final ?justifyContent:FlexJustification;
  @:ts.optional final ?maxWidth:Float;
  @:ts.optional final ?minHeight:Float;
  @:ts.optional final ?minWidth:Float;
  @:ts.optional final ?opacity:Float;
  @:ts.optional final ?overflow:Overflow;
  @:ts.optional final ?padding:Float;
  @:ts.optional final ?paddingBottom:Float;
  @:ts.optional final ?paddingHorizontal:Float;
  @:ts.optional final ?paddingLeft:Float;
  @:ts.optional final ?paddingRight:Float;
  @:ts.optional final ?paddingTop:Float;
  @:ts.optional final ?paddingVertical:Float;
  @:ts.optional final ?width:Float;
}

/** The style of a text. Each field is a field of React Native's `TextStyle`. */
typedef TextLook = {
  @:ts.optional final ?color:String;
  @:ts.optional final ?flex:Float;
  @:ts.optional final ?flexShrink:Float;
  @:ts.optional final ?fontSize:Float;
  @:ts.optional final ?fontWeight:FontWeight;
  @:ts.optional final ?lineHeight:Float;
  @:ts.optional final ?textAlign:TextAlignment;
}

/** The style of a picture. */
typedef PictureLook = {
  final width:Float;
  final height:Float;
}

@:ts.type("'none' | 'button' | 'header' | 'text' | 'alert' | 'progressbar' | 'image' | 'summary'")
enum abstract Role(String) to String {
  final None = "none";
  final Button = "button";
  final Header = "header";
  final Text = "text";
  final Alert = "alert";
  final ProgressBar = "progressbar";
  final Image = "image";
  final Summary = "summary";
}

/** How a screen reader says a change of this part. */
@:ts.type("'none' | 'polite' | 'assertive'")
enum abstract LiveRegion(String) to String {
  final None = "none";
  final Polite = "polite";
  final Assertive = "assertive";
}

typedef ControlState = {
  @:ts.optional final ?busy:Bool;
  @:ts.optional final ?disabled:Bool;
}

typedef RangeValue = {
  final min:Int;
  final max:Int;
  final now:Int;
}

typedef Ripple = {
  final color:String;
}

@:genes.compilerInternal
@:genes.semanticOnly
typedef BoxProps = {
  @:ts.optional final ?accessibilityLabel:String;
  @:ts.optional final ?accessibilityLiveRegion:LiveRegion;
  @:ts.optional final ?accessibilityRole:Role;
  @:ts.optional final ?accessibilityValue:RangeValue;
  @:ts.optional final ?accessible:Bool;
  @:ts.optional final ?children:Node;
  @:ts.optional final ?style:BoxLook;
  @:ts.optional final ?testID:String;
}

/** React Native's `View`. */
@:jsRequire("react-native", "View")
@:genes.jsxComponentProps("gamecarry.mobile.native.Native.BoxProps")
extern class Box {}

@:genes.compilerInternal
@:genes.semanticOnly
typedef LabelProps = {
  @:ts.optional final ?accessibilityLabel:String;
  @:ts.optional final ?accessibilityLiveRegion:LiveRegion;
  @:ts.optional final ?accessibilityRole:Role;
  @:ts.optional final ?children:Node;
  @:ts.optional final ?style:TextLook;
  @:ts.optional final ?testID:String;
}

/** React Native's `Text`. Android makes it larger when the person selects large text. */
@:jsRequire("react-native", "Text")
@:genes.jsxComponentProps("gamecarry.mobile.native.Native.LabelProps")
extern class Label {}

@:genes.compilerInternal
@:genes.semanticOnly
typedef TapProps = {
  @:ts.optional final ?accessibilityHint:String;
  @:ts.optional final ?accessibilityLabel:String;
  @:ts.optional final ?accessibilityRole:Role;
  @:ts.optional final ?accessibilityState:ControlState;
  @:ts.optional final ?android_ripple:Ripple;
  @:ts.optional final ?children:Node;
  @:ts.optional final ?disabled:Bool;
  @:ts.optional final ?onPress:PressEvent->Void;
  @:ts.optional final ?style:BoxLook;
  @:ts.optional final ?testID:String;
}

/** React Native's `Pressable`, with the touch ripple of Android. */
@:jsRequire("react-native", "Pressable")
@:genes.jsxComponentProps("gamecarry.mobile.native.Native.TapProps")
extern class Tap {}

@:genes.compilerInternal
@:genes.semanticOnly
typedef ScrollProps = {
  @:ts.optional final ?children:Node;
  @:ts.optional final ?contentContainerStyle:BoxLook;
  @:ts.optional final ?style:BoxLook;
  @:ts.optional final ?testID:String;
}

/** React Native's `ScrollView`. */
@:jsRequire("react-native", "ScrollView")
@:genes.jsxComponentProps("gamecarry.mobile.native.Native.ScrollProps")
extern class Scroll {}

@:ts.type("'dark-content' | 'light-content'")
enum abstract StatusIcons(String) to String {
  final Dark = "dark-content";
  final Light = "light-content";
}

@:genes.compilerInternal
@:genes.semanticOnly
typedef StatusBarProps = {
  final barStyle:StatusIcons;
}

/** Android draws these icons over the app's edge-to-edge background. */
@:jsRequire("react-native", "StatusBar")
@:genes.jsxComponentProps("gamecarry.mobile.native.Native.StatusBarProps")
extern class StatusBar {}

/** A picture in the application package. Metro gives it this value. */
@:ts.type("import('react-native').ImageSourcePropType")
extern class PictureSource {}

@:genes.compilerInternal
@:genes.semanticOnly
typedef PictureProps = {
  final source:PictureSource;
  final style:PictureLook;

  /** A screen reader does not say a picture that only decorates. */
  @:ts.optional final ?accessible:Bool;

  @:ts.optional final ?accessibilityLabel:String;
  @:ts.optional final ?testID:String;
}

/** React Native's `Image`. */
@:jsRequire("react-native", "Image")
@:genes.jsxComponentProps("gamecarry.mobile.native.Native.PictureProps")
extern class Picture {}

typedef WindowSize = {
  final width:Float;
  final height:Float;

  /** 1 for the normal text size of Android. Larger when the person selects large text. */
  final fontScale:Float;
}

typedef Insets = {
  final top:Float;
  final bottom:Float;
  final left:Float;
  final right:Float;
}

typedef Subscription = {
  function remove():Void;
}

typedef UrlEvent = {
  final url:String;
}

extern class NativeHooks {
  /** `"dark"`, `"light"`, or nothing when Android does not say. */
  @:genes.reactHook
  @:jsRequire("react-native", "useColorScheme")
  static function useColorScheme():Null<String>;

  @:genes.reactHook
  @:jsRequire("react-native", "useWindowDimensions")
  static function useWindowDimensions():WindowSize;

  /** The parts of the screen that the system bars and a camera cut-out cover. */
  @:genes.reactHook
  @:jsRequire("react-native-safe-area-context", "useSafeAreaInsets")
  static function useSafeAreaInsets():Insets;
}

@:genes.compilerInternal
@:genes.semanticOnly
typedef SafeAreaProps = {
  @:ts.optional final ?children:Node;
}

@:jsRequire("react-native-safe-area-context", "SafeAreaProvider")
@:genes.jsxComponentProps("gamecarry.mobile.native.Native.SafeAreaProps")
extern class SafeArea {}

@:jsRequire("react-native", "BackHandler")
extern class BackButton {
  /** `handler` returns `true` when the application used the back gesture. */
  static function addEventListener(event:BackEvent, handler:Void->Bool):Subscription;
}

@:ts.type("'hardwareBackPress'")
enum abstract BackEvent(String) to String {
  final Press = "hardwareBackPress";
}

@:jsRequire("react-native", "Linking")
extern class Links {
  /** The address that started the application. Another application selects it. */
  static function getInitialURL():Promise<Null<String>>;

  static function addEventListener(event:LinkEvent, handler:UrlEvent->Void):Subscription;
}

@:ts.type("'url'")
enum abstract LinkEvent(String) to String {
  final Url = "url";
}
