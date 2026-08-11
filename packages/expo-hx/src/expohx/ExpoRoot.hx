package expohx;

import genes.react.Element;

/**
 * Registers one zero-property React component as the Expo application root.
 *
 * This exact first slice keeps Expo's environment setup and App Registry
 * integration in the official runtime. Broader root-property forms can be
 * added only when a real consumer requires them.
 */
extern class ExpoRoot {
  @:jsRequire("expo", "registerRootComponent")
  static function register(component:Void->Element):Void;
}
