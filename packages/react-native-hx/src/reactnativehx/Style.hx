package reactnativehx;

/** Closed flex alignment values used by the reviewed view-style subset. */
@:ts.type("'center' | 'flex-start' | 'flex-end' | 'stretch'")
enum abstract FlexAlignment(String) to String {
  final Center = "center";
  final FlexStart = "flex-start";
  final FlexEnd = "flex-end";
  final Stretch = "stretch";
}

/** Closed flex distribution values used by the reviewed view-style subset. */
@:ts.type("'center' | 'flex-start' | 'flex-end' | 'space-between'")
enum abstract FlexJustification(String) to String {
  final Center = "center";
  final FlexStart = "flex-start";
  final FlexEnd = "flex-end";
  final SpaceBetween = "space-between";
}

/** Closed text alignments used by the reviewed text-style subset. */
@:ts.type("'auto' | 'left' | 'right' | 'center' | 'justify'")
enum abstract TextAlignment(String) to String {
  final Auto = "auto";
  final Left = "left";
  final Right = "right";
  final Center = "center";
  final Justify = "justify";
}

/** Closed font weights used by the reviewed text-style subset. */
@:ts.type("'400' | '600' | '700'")
enum abstract FontWeight(String) to String {
  final Regular = "400";
  final SemiBold = "600";
  final Bold = "700";
}

/**
 * Small, exact view-style contract proven by GameCarry's first Expo screen.
 *
 * This is not a claim to model every React Native style. Add a field only with
 * a Haxe fixture and React Native's own strict TypeScript declaration check.
 */
typedef ViewStyle = {
  @:ts.optional
  final ?alignItems:FlexAlignment;

  @:ts.optional
  final ?backgroundColor:String;

  @:ts.optional
  final ?borderColor:String;

  @:ts.optional
  final ?borderRadius:Float;

  @:ts.optional
  final ?borderWidth:Float;

  @:ts.optional
  final ?flex:Float;

  @:ts.optional
  final ?gap:Float;

  @:ts.optional
  final ?justifyContent:FlexJustification;

  @:ts.optional
  final ?padding:Float;

  @:ts.optional
  final ?paddingHorizontal:Float;

  @:ts.optional
  final ?paddingVertical:Float;
}

/** Exact text-style contract proven by the first Expo screen. */
typedef TextStyle = {
  @:ts.optional
  final ?color:String;

  @:ts.optional
  final ?fontSize:Float;

  @:ts.optional
  final ?fontWeight:FontWeight;

  @:ts.optional
  final ?lineHeight:Float;

  @:ts.optional
  final ?textAlign:TextAlignment;
}
