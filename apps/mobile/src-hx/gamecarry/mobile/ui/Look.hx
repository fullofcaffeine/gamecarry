package gamecarry.mobile.ui;

import gamecarry.design.ShelfTheme;
import gamecarry.mobile.native.Native.Insets;
import uihx.core.Theme.Palette;

/** What the screen is like now. The application reads it from Android, and a test invents it. */
typedef Frame = {
  final dark:Bool;
  final width:Float;
  final insets:Insets;
}

/**
 * The colors and sizes of the Android screens.
 *
 * The colors are the Shelf palette that the desktop uses, from
 * `gamecarry.design.ShelfTheme`. The sizes are the Shelf scale: spaces of 4 to
 * 48, and corners of 8, 14 and 22. A control is at least 48 high, which is the
 * touch size of Android.
 */
class Look {
  public static inline final TOUCH = 48.0;

  /** A column of text is not wider than this on a tablet. */
  public static inline final COLUMN = 600.0;

  /** From this width, two cards are side by side. */
  public static inline final WIDE = 720.0;

  public static inline final SPACE_1 = 4.0;
  public static inline final SPACE_2 = 8.0;
  public static inline final SPACE_3 = 12.0;
  public static inline final SPACE_4 = 16.0;
  public static inline final SPACE_5 = 24.0;
  public static inline final SPACE_6 = 32.0;

  public static inline final RADIUS_SMALL = 8.0;
  public static inline final RADIUS_MEDIUM = 14.0;
  public static inline final RADIUS_LARGE = 22.0;
  public static inline final RADIUS_PILL = 999.0;

  public static function palette(dark:Bool):Palette
    return dark ? ShelfTheme.theme.dark : ShelfTheme.theme.light;

  public static function isWide(frame:Frame):Bool
    return frame.width >= WIDE;
}
