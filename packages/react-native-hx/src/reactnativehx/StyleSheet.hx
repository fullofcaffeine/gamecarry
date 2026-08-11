package reactnativehx;

/**
 * Exact generic identity of React Native's style-sheet constructor.
 *
 * Haxe validates the caller's named style record. React Native's declarations
 * independently validate the generated object when TypeScript checks it.
 */
@:jsRequire("react-native", "StyleSheet")
extern class StyleSheet {
  static function create<Styles>(styles:Styles):Styles;
}
