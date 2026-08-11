package reactnativehx;

/** Reviewed React Native accessibility roles used by the first mobile slice. */
@:ts.type("'button' | 'header' | 'text'")
enum abstract AccessibilityRole(String) to String {
  final Button = "button";
  final Header = "header";
  final Text = "text";
}
