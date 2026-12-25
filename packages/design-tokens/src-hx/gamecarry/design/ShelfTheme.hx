package gamecarry.design;

import uihx.core.Theme;

/**
 * The colors of the Shelf design, for every GameCarry application.
 *
 * Why: the desktop, web, and mobile applications must show one product. One
 * typed value keeps their colors the same, and a wrong color cannot compile.
 *
 * What: the light and the dark palette from `docs/design/shelf/README.md`.
 * GameCarry owns the values. The `ui-hx` library owns the names and the
 * contrast rule.
 *
 * How: a web application writes this value as CSS with `ShelfThemeCss`. A
 * React Native application can read the same fields directly.
 */
class ShelfTheme {
  public static final theme:Theme = {
    light: {
      background: "#e9ecf8",
      surface: "#ffffff",
      raised: "#f3f5fc",
      border: "#cfd5ea",
      controlBorder: "#6f79a5",
      text: "#141936",
      mutedText: "#4a5278",
      accent: "#3a44c0",
      onAccent: "#ffffff",
      focus: "#141936",
      success: {text: "#136845", surface: "#dcf3e7"},
      warning: {text: "#7d4a00", surface: "#fbeacd"},
      danger: {text: "#ad2218", surface: "#fde3df"}
    },
    dark: {
      background: "#10142b",
      surface: "#191f3d",
      raised: "#232a4f",
      border: "#353e6b",
      controlBorder: "#6c77ae",
      text: "#f1f3ff",
      mutedText: "#b1b8dc",
      accent: "#a9b4ff",
      onAccent: "#10142b",
      focus: "#ffe27a",
      success: {text: "#6fdaa5", surface: "#153a33"},
      warning: {text: "#f5bd6b", surface: "#40301a"},
      danger: {text: "#ff9a8f", surface: "#4a1f24"}
    }
  };
}
