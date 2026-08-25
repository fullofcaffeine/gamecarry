package gamecarry.contracts;

/** One admitted segment in a declarative plugin include or exclusion. */
enum PluginMatcherSegment {
  LiteralSegment(value:String);
  AnyOneSegment;
  RecursiveSegments;
}

/** Stable diagnostic detail returned by the shared matcher parser. */
typedef PluginMatcherProblem = {
  final codeSuffix:String;
  final message:String;
}

enum PluginMatcherParseResult {
  MatcherAccepted(segments:Array<PluginMatcherSegment>);
  MatcherRejected(problem:PluginMatcherProblem);
}

/**
 * Defines the wildcard grammar shared by plugin manifests and authority plans.
 *
 * The codecs keep separate wire types and diagnostic namespaces. This parser
 * owns the common relative-path and whole-segment wildcard rules, so a valid
 * manifest matcher cannot acquire different meaning during planning.
 */
class PluginMatcherGrammar {
  static final WINDOWS_DEVICE = ~/^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$/i;

  public static function parse(value:String, requireLiteralRoot:Bool):PluginMatcherParseResult {
    if (value.indexOf("\\") >= 0)
      return problem("path.separator", "Use forward slashes in matcher paths.");
    if (value.indexOf(String.fromCharCode(0)) >= 0)
      return problem("path.nul", "A matcher path must not contain a NUL byte.");
    if (StringTools.startsWith(value, "/") || ~/^[A-Za-z]:/.match(value)
      || StringTools.startsWith(value, "//"))
      return problem("path.absolute", "A matcher path must be relative to its logical root.");

    final raw = value.split("/");
    for (segment in raw) {
      if (segment.length == 0 || segment == "." || segment == "..")
        return problem("path.traversal",
          "A matcher path must not contain empty, current, or parent segments.");
      if (segment.indexOf(":") >= 0)
        return problem("path.alternate-stream", "A matcher segment must not contain a colon.");
      if (StringTools.endsWith(segment, ".") || StringTools.endsWith(segment, " "))
        return problem("path.trailing-alias", "A matcher segment must not end with a dot or space.");
      if (WINDOWS_DEVICE.match(segment))
        return problem("path.device-name", "A matcher segment must not use a Windows device name.");
    }

    if (value == "*" || value == "**" || value == "**/*")
      return problem("path.over-broad", "A matcher must not select an entire granted root.");

    final segments:Array<PluginMatcherSegment> = [];
    for (index in 0...raw.length) {
      final segment = raw[index];
      if (segment == "*")
        segments.push(AnyOneSegment);
      else if (segment == "**") {
        if (index != raw.length - 1)
          return problem("glob.recursive-position", "The recursive segment must be the final segment.");
        segments.push(RecursiveSegments);
      } else {
        if (containsGlob(segment))
          return problem("glob.syntax", "Only whole-segment * and final ** wildcards are supported.");
        segments.push(LiteralSegment(segment));
      }
    }

    if (requireLiteralRoot)
      switch segments[0] {
        case LiteralSegment(_):
        case _:
          return problem("path.over-broad", "An include must start with a literal directory name.");
      }
    return MatcherAccepted(segments);
  }

  static function containsGlob(value:String):Bool
    return value.indexOf("*") >= 0 || value.indexOf("?") >= 0 || value.indexOf("[") >= 0
      || value.indexOf("]") >= 0 || value.indexOf("{") >= 0 || value.indexOf("}") >= 0;

  static function problem(codeSuffix:String, message:String):PluginMatcherParseResult
    return MatcherRejected({codeSuffix: codeSuffix, message: message});
}
