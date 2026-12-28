package gamecarry.engine.bundle;

/** Limits for one source folder, the same on each host. A `.mcworld` file is such a folder too. */
class SourceFolderLimits {
  /** Files and all parent folders below the root, including folders omitted from a ZIP list. */
  public static inline final MAX_ENTRIES = 100000;

  /** Most names in one path. */
  public static inline final MAX_DEPTH = 32;

  /**
   * Longest path below the selected folder, in UTF-8 bytes.
   *
   * The Bedrock inventory refuses a whole logical path above 1024 UTF-8 bytes.
   * A caller puts `minecraftWorlds/NAME/` in front of every path, which is at
   * most 16 + 255 + 1 = 272 bytes. 1024 - 272 leaves 752.
   */
  public static inline final MAX_PATH_BYTES = 752;

  /** A larger `.json` file is copied, but nobody reads its text. */
  public static inline final MAX_TEXT_BYTES = 1048576;

  public static inline final MAX_ALL_TEXT_BYTES = 67108864;
}
