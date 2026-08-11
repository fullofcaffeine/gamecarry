package gamecarry.contracts;

import gamecarry.contracts.Common.EngineCompatibility;
import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.Common.RestoreMechanism;
import gamecarry.contracts.Common.SensitivityClass;
import gamecarry.contracts.PluginManifest.ArtifactGrouping;
import gamecarry.contracts.PluginManifest.ArtifactRule;
import gamecarry.contracts.PluginManifest.ArtifactTransform;
import gamecarry.contracts.PluginManifest.ConflictPolicy;
import gamecarry.contracts.PluginManifest.GroupingKind;
import gamecarry.contracts.PluginManifest.HostCapability;
import gamecarry.contracts.PluginManifest.InstallationRule;
import gamecarry.contracts.PluginManifest.LocatorKind;
import gamecarry.contracts.PluginManifest.PlatformLocator;
import gamecarry.contracts.PluginManifest.PluginGame;
import gamecarry.contracts.PluginManifest.PluginExtensions;
import gamecarry.contracts.PluginManifest.PluginPrecondition;
import gamecarry.contracts.PluginManifest.PluginRoot;
import gamecarry.contracts.PluginManifest.PreconditionKind;
import gamecarry.contracts.PluginManifest.RestoreTarget;
import gamecarry.contracts.PluginManifest.TransformId;

/**
 * Security-oriented decoder for declarative game plugins.
 *
 * Unlike ordinary persisted contracts, plugin manifests describe future host
 * operations. Unknown operational fields therefore fail closed: `incldue`
 * must not be mistaken for `include`, and `shell.exec` must never become an
 * accidental capability. Non-operational forward data belongs under the
 * explicit, namespaced `extensions` object.
 *
 * Diagnostics use JSON paths such as `$.artifactRules[0].includes[0]`, which
 * lets an editor or LLM identify the exact authored value without relying on
 * generated TypeScript or host-specific parser text.
 */
class PluginManifestCodec {
  static final WINDOWS_DEVICE = ~/^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$/i;
  static final CAPABILITIES = [
    "known_folder.resolve", "environment.read_named", "package.detect", "registry.read", "process.detect",
    "filesystem.enumerate", "filesystem.read", "filesystem.write", "filesystem.atomic_replace",
    "archive.zip", "archive.unzip_safe", "json.read", "json.query", "hash.compute", "document.open",
    "document.save", "external.open_file", "cloud.read", "cloud.write"
  ];

  static final PLATFORMS = ["windows", "macos", "linux", "android", "ios"];
  static final LOCATOR_KINDS = ["knownFolder", "environment", "package"];
  static final KNOWN_FOLDER_IDS = ["roamingAppData"];
  static final ENVIRONMENT_IDS:Array<String> = [];
  static final PACKAGE_IDS:Array<String> = [];
  static final PROCESS_IDS = ["synthetic-game"];
  static final PRECONDITION_KINDS = ["pathExists", "jsonFieldEquals", "processAbsent"];
  static final GROUPING_KINDS = ["eachMatch", "parentDirectory", "singleArtifact"];
  static final TRANSFORMS = ["identity", "zipProjection", "jsonCanonical"];
  static final RESTORE_MECHANISMS = [
    "directCopy", "merge", "nativeImport", "guidedExternalFlow", "installRecipe", "unsupported"
  ];
  static final CONFLICT_POLICIES = ["reject", "replaceAtomically", "merge"];
  static final PORTABILITY = [
    "crossPlatform", "sameGameFamily", "samePlatform", "sameInstallation", "accountManaged", "protected", "unknown"
  ];
  static final SENSITIVITY = ["public", "personal", "sensitive", "secret"];

  public static function decode(json:String):ContractDecodeResult<PluginManifest> {
    var parsed:Dynamic;
    try {
      parsed = haxe.Json.parse(json);
    } catch (error:Dynamic) {
      return Rejected(new ContractDecodeError("json.syntax", "$", "Input is not valid JSON."));
    }

    try {
      return Decoded(readManifest(parsed, "$"));
    } catch (abort:PluginDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  static function readManifest(value:Dynamic, path:String):PluginManifest {
    final object = closedObject(value, path, [
      "formatVersion", "id", "version", "game", "engineCompatibility", "capabilities", "installations",
      "artifactRules", "extensions"
    ]);
    final formatVersion = readVersion(object, path);
    final game = readGame(required(object, "game", path), '$path.game');
    final capabilities = uniqueStrings(
      arrayField(object, "capabilities", path, function(value, itemPath) return cast allowedString(value, itemPath, CAPABILITIES)),
      '$path.capabilities'
    );
    final installations = arrayField(object, "installations", path, readInstallation);
    final artifactRules = arrayField(object, "artifactRules", path, readArtifactRule);

    validateUniqueIds(installations.map(rule -> rule.id), '$path.installations');
    validateUniqueIds(artifactRules.map(rule -> rule.id), '$path.artifactRules');
    validateInstallations(installations, game, capabilities, path);
    validateArtifactRules(artifactRules, installations, capabilities, path);

    return {
      formatVersion: formatVersion,
      id: identifierField(object, "id", path),
      version: semanticVersionField(object, "version", path),
      game: game,
      engineCompatibility: readEngineCompatibility(required(object, "engineCompatibility", path), '$path.engineCompatibility'),
      capabilities: capabilities,
      installations: installations,
      artifactRules: artifactRules,
      extensions: readExtensions(optional(object, "extensions"), '$path.extensions')
    };
  }

  static function readGame(value:Dynamic, path:String):PluginGame {
    final object = closedObject(value, path, ["id", "displayName", "publisher", "editions"]);
    final editions = uniqueStrings(stringArrayField(object, "editions", path), '$path.editions');
    if (editions.length == 0)
      reject("plugin.editions.empty", '$path.editions', "At least one game edition is required.");
    return {
      id: identifierField(object, "id", path),
      displayName: nonEmptyField(object, "displayName", path),
      publisher: optionalStringField(object, "publisher", path),
      editions: editions
    };
  }

  static function readEngineCompatibility(value:Dynamic, path:String):EngineCompatibility {
    final object = closedObject(value, path, ["minimum", "maximumMajor"]);
    return {
      minimum: semanticVersionField(object, "minimum", path),
      maximumMajor: nonNegativeIntField(object, "maximumMajor", path)
    };
  }

  static function readInstallation(value:Dynamic, path:String):InstallationRule {
    final object = closedObject(value, path, ["id", "platform", "edition", "roots", "preconditions"]);
    final roots = arrayField(object, "roots", path, readRoot);
    if (roots.length == 0)
      reject("plugin.roots.empty", '$path.roots', "An installation must grant at least one logical root.");
    validateUniqueIds(roots.map(root -> root.id), '$path.roots');
    return {
      id: identifierField(object, "id", path),
      platform: allowedField(object, "platform", path, PLATFORMS),
      edition: identifierField(object, "edition", path),
      roots: roots,
      preconditions: arrayField(object, "preconditions", path, readPrecondition)
    };
  }

  static function readRoot(value:Dynamic, path:String):PluginRoot {
    final object = closedObject(value, path, ["id", "locator"]);
    return {
      id: identifierField(object, "id", path),
      locator: readLocator(required(object, "locator", path), '$path.locator')
    };
  }

  static function readLocator(value:Dynamic, path:String):PlatformLocator {
    final object = closedObject(value, path, ["kind", "name", "relativePath"]);
    final kind:LocatorKind = cast allowedField(object, "kind", path, LOCATOR_KINDS);
    final name = identifierField(object, "name", path);
    final catalog = switch kind {
      case KnownFolder: KNOWN_FOLDER_IDS;
      case Environment: ENVIRONMENT_IDS;
      case Package: PACKAGE_IDS;
    };
    if (catalog.indexOf(name) < 0)
      reject("plugin.catalog.unknown", '$path.name', 'Unknown trusted host-fact ID "$name".');
    return {
      kind: kind,
      name: name,
      relativePath: containedPathField(object, "relativePath", path, false, true)
    };
  }

  static function readPrecondition(value:Dynamic, path:String):PluginPrecondition {
    final object = closedObject(value, path, ["kind", "rootId", "relativePath", "subject", "expected"]);
    final result:PluginPrecondition = {
      kind: cast allowedField(object, "kind", path, PRECONDITION_KINDS),
      rootId: optionalIdentifierField(object, "rootId", path),
      relativePath: optionalContainedPathField(object, "relativePath", path, false, true),
      subject: optionalStringField(object, "subject", path),
      expected: optionalStringField(object, "expected", path)
    };

    switch (result.kind) {
      case PathExists:
        requirePresent(result.rootId, '$path.rootId', "pathExists requires a logical root.");
        requirePresent(result.relativePath, '$path.relativePath', "pathExists requires a contained path.");
        requireAbsent(result.subject, '$path.subject', "pathExists does not use subject.");
        requireAbsent(result.expected, '$path.expected', "pathExists does not use expected.");
      case JsonFieldEquals:
        requirePresent(result.rootId, '$path.rootId', "jsonFieldEquals requires a logical root.");
        requirePresent(result.relativePath, '$path.relativePath', "jsonFieldEquals requires a contained path.");
        requirePresent(result.subject, '$path.subject', "jsonFieldEquals requires a JSON field selector.");
        requirePresent(result.expected, '$path.expected', "jsonFieldEquals requires an expected scalar value.");
      case ProcessAbsent:
        requirePresent(result.subject, '$path.subject', "processAbsent requires a reviewed process or package identity.");
        if (result.subject != null) {
          identifier(result.subject, '$path.subject');
          if (PROCESS_IDS.indexOf(result.subject) < 0)
            reject("plugin.catalog.unknown", '$path.subject', 'Unknown trusted host-fact ID "${result.subject}".');
        }
        requireAbsent(result.rootId, '$path.rootId', "processAbsent does not use a filesystem root.");
        requireAbsent(result.relativePath, '$path.relativePath', "processAbsent does not use a path.");
        requireAbsent(result.expected, '$path.expected', "processAbsent does not use expected.");
    }
    return result;
  }

  static function readArtifactRule(value:Dynamic, path:String):ArtifactRule {
    final object = closedObject(value, path, [
      "id", "rootId", "includes", "excludes", "kind", "portability", "sensitivity", "grouping", "transforms",
      "restoreTargets", "preconditions"
    ]);
    final includes = stringArrayField(object, "includes", path);
    if (includes.length == 0)
      reject("plugin.includes.empty", '$path.includes', "At least one contained include pattern is required.");
    for (index in 0...includes.length)
      validateGlob(includes[index], '$path.includes[$index]', true);
    final excludes = stringArrayField(object, "excludes", path);
    for (index in 0...excludes.length)
      validateGlob(excludes[index], '$path.excludes[$index]', false);

    return {
      id: identifierField(object, "id", path),
      rootId: identifierField(object, "rootId", path),
      includes: uniqueStrings(includes, '$path.includes'),
      excludes: uniqueStrings(excludes, '$path.excludes'),
      kind: identifierField(object, "kind", path),
      portability: cast allowedField(object, "portability", path, PORTABILITY),
      sensitivity: cast allowedField(object, "sensitivity", path, SENSITIVITY),
      grouping: readGrouping(required(object, "grouping", path), '$path.grouping'),
      transforms: arrayField(object, "transforms", path, readTransform),
      restoreTargets: arrayField(object, "restoreTargets", path, readRestoreTarget),
      preconditions: arrayField(object, "preconditions", path, readPrecondition)
    };
  }

  static function readGrouping(value:Dynamic, path:String):ArtifactGrouping {
    final object = closedObject(value, path, ["kind"]);
    return {kind: cast allowedField(object, "kind", path, GROUPING_KINDS)};
  }

  static function readTransform(value:Dynamic, path:String):ArtifactTransform {
    final object = closedObject(value, path, ["id"]);
    return {id: cast allowedField(object, "id", path, TRANSFORMS)};
  }

  static function readRestoreTarget(value:Dynamic, path:String):RestoreTarget {
    final object = closedObject(value, path, ["platform", "rootId", "relativePath", "mechanism", "conflictPolicy"]);
    return {
      platform: allowedField(object, "platform", path, PLATFORMS),
      rootId: identifierField(object, "rootId", path),
      relativePath: containedPathField(object, "relativePath", path, false, true),
      mechanism: cast allowedField(object, "mechanism", path, RESTORE_MECHANISMS),
      conflictPolicy: cast allowedField(object, "conflictPolicy", path, CONFLICT_POLICIES)
    };
  }

  static function validateInstallations(
    installations:Array<InstallationRule>,
    game:PluginGame,
    capabilities:Array<HostCapability>,
    path:String
  ):Void {
    for (index in 0...installations.length) {
      final rule = installations[index];
      final rulePath = '$path.installations[$index]';
      if (game.editions.indexOf(rule.edition) < 0)
        reject("plugin.edition.reference", '$rulePath.edition', 'Unknown game edition "${rule.edition}".');
      for (rootIndex in 0...rule.roots.length) {
        final requiredCapability = locatorCapability(rule.roots[rootIndex].locator.kind);
        requireCapability(capabilities, requiredCapability, '$rulePath.roots[$rootIndex].locator.kind');
      }
      validatePreconditions(rule.preconditions, rule.roots.map(root -> root.id), capabilities, '$rulePath.preconditions');
    }
  }

  static function validateArtifactRules(
    rules:Array<ArtifactRule>,
    installations:Array<InstallationRule>,
    capabilities:Array<HostCapability>,
    path:String
  ):Void {
    final allRoots = new Map<String, Bool>();
    final rootsByPlatform = new Map<String, Map<String, Bool>>();
    for (installation in installations) {
      final platformRoots = rootsByPlatform.exists(installation.platform) ? rootsByPlatform[installation.platform] : new Map<String, Bool>();
      for (root in installation.roots) {
        allRoots[root.id] = true;
        platformRoots[root.id] = true;
      }
      rootsByPlatform[installation.platform] = platformRoots;
    }

    for (index in 0...rules.length) {
      final rule = rules[index];
      final rulePath = '$path.artifactRules[$index]';
      if (!allRoots.exists(rule.rootId))
        reject("plugin.root.reference", '$rulePath.rootId', 'Unknown logical root "${rule.rootId}".');
      requireCapability(capabilities, "filesystem.enumerate", '$rulePath.includes');
      requireCapability(capabilities, "filesystem.read", '$rulePath.includes');
      validatePreconditions(rule.preconditions, [rule.rootId], capabilities, '$rulePath.preconditions');
      for (transformIndex in 0...rule.transforms.length) {
        final transformPath = '$rulePath.transforms[$transformIndex].id';
        switch (rule.transforms[transformIndex].id) {
          case Identity:
          case ZipProjection: requireCapability(capabilities, "archive.zip", transformPath);
          case JsonCanonical: requireCapability(capabilities, "json.read", transformPath);
        }
      }
      for (targetIndex in 0...rule.restoreTargets.length) {
        final target = rule.restoreTargets[targetIndex];
        final targetPath = '$rulePath.restoreTargets[$targetIndex]';
        if (!rootsByPlatform.exists(target.platform) || !rootsByPlatform[target.platform].exists(target.rootId))
          reject("plugin.restore-root.reference", '$targetPath.rootId',
            'Root "${target.rootId}" is not granted for platform "${target.platform}".');
        if (target.mechanism != Unsupported)
          requireCapability(capabilities, "filesystem.write", '$targetPath.mechanism');
        if (target.conflictPolicy == ReplaceAtomically)
          requireCapability(capabilities, "filesystem.atomic_replace", '$targetPath.conflictPolicy');
      }
    }
  }

  static function validatePreconditions(
    conditions:Array<PluginPrecondition>,
    allowedRoots:Array<String>,
    capabilities:Array<HostCapability>,
    path:String
  ):Void {
    for (index in 0...conditions.length) {
      final condition = conditions[index];
      final itemPath = '$path[$index]';
      if (condition.rootId != null && allowedRoots.indexOf(condition.rootId) < 0)
        reject("plugin.precondition-root.reference", '$itemPath.rootId', 'Unknown logical root "${condition.rootId}".');
      switch (condition.kind) {
        case PathExists: requireCapability(capabilities, "filesystem.enumerate", '$itemPath.kind');
        case JsonFieldEquals:
          requireCapability(capabilities, "json.read", '$itemPath.kind');
          requireCapability(capabilities, "json.query", '$itemPath.kind');
        case ProcessAbsent: requireCapability(capabilities, "process.detect", '$itemPath.kind');
      }
    }
  }

  static function validateGlob(value:String, path:String, requireLiteralRoot:Bool):Void {
    validateContainedPath(value, path, true, false);
    if (value == "*" || value == "**" || value == "**/*")
      reject("plugin.path.over-broad", path, "A rule may not select an entire granted root.");
    final first = value.split("/")[0];
    if (requireLiteralRoot && containsGlob(first))
      reject("plugin.path.over-broad", path, "An include must begin with a literal directory name.");
    final segments = value.split("/");
    for (index in 0...segments.length) {
      final segment = segments[index];
      if (segment == "*")
        continue;
      if (segment == "**") {
        if (index != segments.length - 1)
          reject("plugin.glob.recursive-position", path, "The recursive segment must be the final segment.");
        continue;
      }
      if (containsGlob(segment))
        reject("plugin.glob.syntax", path, "Only whole-segment * and final ** wildcards are supported.");
    }
  }

  static function validateContainedPath(value:String, path:String, allowGlob:Bool, allowRoot:Bool):Void {
    if (value.indexOf("\\") >= 0)
      reject("plugin.path.separator", path, "Use forward slashes in manifest paths.");
    if (value.indexOf(String.fromCharCode(0)) >= 0)
      reject("plugin.path.nul", path, "A path may not contain a NUL byte.");
    if (StringTools.startsWith(value, "/") || ~/^[A-Za-z]:/.match(value) || StringTools.startsWith(value, "//"))
      reject("plugin.path.absolute", path, "Paths must be relative to a granted logical root.");
    if (value == ".") {
      if (allowRoot)
        return;
      reject("plugin.path.over-broad", path, "A rule may not select an entire granted root.");
    }
    final segments = value.split("/");
    for (segment in segments) {
      if (segment.length == 0 || segment == "." || segment == "..")
        reject("plugin.path.traversal", path, "Paths may not contain empty, current-directory, or parent-directory segments.");
      if (!allowGlob && containsGlob(segment))
        reject("plugin.path.glob", path, "This path must be literal; glob characters are not allowed.");
      if (segment.indexOf(":") >= 0)
        reject("plugin.path.alternate-stream", path, "A path segment must not contain a colon.");
      if (StringTools.endsWith(segment, ".") || StringTools.endsWith(segment, " "))
        reject("plugin.path.trailing-alias", path, "A path segment must not end with a dot or space.");
      if (WINDOWS_DEVICE.match(segment))
        reject("plugin.path.device-name", path, "A path segment must not use a Windows device name.");
    }
  }

  static function readExtensions(value:Dynamic, path:String):PluginExtensions {
    if (value == null)
      return {};
    final object = expectObject(value, path);
    final namespaced = ~/^[a-z][a-z0-9]*(\.[a-z][a-z0-9-]*)+$/;
    for (name in Reflect.fields(object))
      if (!namespaced.match(name))
        reject("plugin.extension.namespace", '$path.$name', "Extension keys must be lowercase namespaced identifiers.");
    return object;
  }

  static function readVersion(object:Dynamic, path:String):String {
    final version = nonEmptyField(object, "formatVersion", path);
    final parts = version.split("@");
    if (parts.length != 2 || parts[0] != "gamecarry.plugin")
      reject("version.schema", '$path.formatVersion', 'Expected schema "gamecarry.plugin".');
    final components = parts[1].split(".");
    if (components.length < 1 || components.length > 2 || !canonicalDigits(components[0])
      || (components.length == 2 && !canonicalDigits(components[1])))
      reject("version.syntax", '$path.formatVersion', "Expected @<major> or @<major>.<minor>.");
    if (components[0] != "1")
      reject("version.major", '$path.formatVersion', 'Unsupported major version ${components[0]}.');
    return version;
  }

  static function semanticVersionField(object:Dynamic, name:String, path:String):String {
    final value = nonEmptyField(object, name, path);
    if (!~/^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?$/.match(value))
      reject("plugin.semver", '$path.$name', "Expected a semantic version such as 1.2.3 or 1.2.3-beta.1.");
    return value;
  }

  static function identifierField(object:Dynamic, name:String, path:String):String
    return identifier(nonEmptyField(object, name, path), '$path.$name');

  static function optionalIdentifierField(object:Dynamic, name:String, path:String):Null<String> {
    final value = optionalStringField(object, name, path);
    return value == null ? null : identifier(value, '$path.$name');
  }

  static function identifier(value:String, path:String):String {
    if (!~/^[A-Za-z0-9][A-Za-z0-9._-]*$/.match(value))
      reject("plugin.identifier", path, "Expected letters, digits, dots, underscores, or hyphens.");
    return value;
  }

  static function containedPathField(object:Dynamic, name:String, path:String, allowGlob:Bool, allowRoot:Bool):String {
    final value = nonEmptyField(object, name, path);
    validateContainedPath(value, '$path.$name', allowGlob, allowRoot);
    return value;
  }

  static function optionalContainedPathField(
    object:Dynamic,
    name:String,
    path:String,
    allowGlob:Bool,
    allowRoot:Bool
  ):Null<String> {
    final value = optionalStringField(object, name, path);
    if (value != null)
      validateContainedPath(value, '$path.$name', allowGlob, allowRoot);
    return value;
  }

  static function requireCapability(capabilities:Array<HostCapability>, required:String, path:String):Void
    if (capabilities.indexOf(cast required) < 0)
      reject("plugin.capability.required", path, 'This declaration requires capability "$required".');

  static function locatorCapability(kind:LocatorKind):String
    return switch (kind) {
      case KnownFolder: "known_folder.resolve";
      case Environment: "environment.read_named";
      case Package: "package.detect";
    };

  static function validateUniqueIds(values:Array<String>, path:String):Void {
    final seen = new Map<String, Bool>();
    for (index in 0...values.length) {
      if (seen.exists(values[index]))
        reject("plugin.id.duplicate", '$path[$index].id', 'Duplicate id "${values[index]}".');
      seen[values[index]] = true;
    }
  }

  static function uniqueStrings<T:String>(values:Array<T>, path:String):Array<T> {
    final seen = new Map<String, Bool>();
    for (index in 0...values.length) {
      final value:String = values[index];
      if (seen.exists(value))
        reject("plugin.value.duplicate", '$path[$index]', 'Duplicate value "$value".');
      seen[value] = true;
    }
    return values;
  }

  static function canonicalDigits(value:String):Bool {
    if (value.length == 0 || (value.length > 1 && value.charAt(0) == "0"))
      return false;
    for (index in 0...value.length) {
      final code = value.charCodeAt(index);
      if (code == null || code < "0".code || code > "9".code)
        return false;
    }
    return true;
  }

  static function containsGlob(value:String):Bool
    return value.indexOf("*") >= 0 || value.indexOf("?") >= 0 || value.indexOf("[") >= 0 || value.indexOf("]") >= 0;

  static function closedObject(value:Dynamic, path:String, allowed:Array<String>):Dynamic {
    final object = expectObject(value, path);
    for (name in Reflect.fields(object))
      if (allowed.indexOf(name) < 0)
        reject("plugin.field.unknown", '$path.$name', 'Unknown field "$name".');
    return object;
  }

  static function expectObject(value:Dynamic, path:String):Dynamic {
    if (value == null || !Reflect.isObject(value) || Std.isOfType(value, Array))
      reject("field.object", path, "Expected an object.");
    return value;
  }

  static function required(object:Dynamic, name:String, path:String):Dynamic {
    if (!Reflect.hasField(object, name))
      reject("field.required", '$path.$name', "Required field is missing.");
    return Reflect.field(object, name);
  }

  static function optional(object:Dynamic, name:String):Dynamic
    return Reflect.hasField(object, name) ? Reflect.field(object, name) : null;

  static function nonEmptyField(object:Dynamic, name:String, path:String):String
    return nonEmptyString(required(object, name, path), '$path.$name');

  static function nonEmptyString(value:Dynamic, path:String):String {
    if (!Std.isOfType(value, String) || StringTools.trim(cast value).length == 0)
      reject("field.string", path, "Expected a non-empty string.");
    return cast value;
  }

  static function optionalStringField(object:Dynamic, name:String, path:String):Null<String> {
    final value = optional(object, name);
    return value == null ? null : nonEmptyString(value, '$path.$name');
  }

  static function nonNegativeIntField(object:Dynamic, name:String, path:String):Int {
    final value = required(object, name, path);
    final result = switch Type.typeof(value) {
      case TInt: cast(value, Int);
      case TFloat:
        final number:Float = cast value;
        if (!Math.isFinite(number) || Math.floor(number) != number)
          reject("field.integer", '$path.$name', "Expected an integer.");
        Std.int(number);
      default: reject("field.integer", '$path.$name', "Expected an integer.");
    };
    if (result < 0)
      reject("field.integer", '$path.$name', "Expected a non-negative integer.");
    return result;
  }

  static function allowedField(object:Dynamic, name:String, path:String, allowed:Array<String>):String
    return allowedString(required(object, name, path), '$path.$name', allowed);

  static function allowedString(value:Dynamic, path:String, allowed:Array<String>):String {
    final text = nonEmptyString(value, path);
    if (allowed.indexOf(text) < 0)
      reject("field.enum", path, 'Unsupported value "$text".');
    return text;
  }

  static function stringArrayField(object:Dynamic, name:String, path:String):Array<String>
    return arrayField(object, name, path, function(value, itemPath) return nonEmptyString(value, itemPath));

  static function arrayField<T>(object:Dynamic, name:String, path:String, reader:Dynamic->String->T):Array<T> {
    final value = required(object, name, path);
    if (!Std.isOfType(value, Array))
      reject("field.array", '$path.$name', "Expected an array.");
    final values:Array<Dynamic> = cast value;
    final result:Array<T> = [];
    for (index in 0...values.length)
      result.push(reader(values[index], '$path.$name[$index]'));
    return result;
  }

  static function requirePresent(value:Null<String>, path:String, message:String):Void
    if (value == null)
      reject("plugin.field.required", path, message);

  static function requireAbsent(value:Null<String>, path:String, message:String):Void
    if (value != null)
      reject("plugin.field.unused", path, message);

  static function reject(code:String, path:String, message:String):Dynamic
    throw new PluginDecodeAbort(new ContractDecodeError(code, path, message));
}

private class PluginDecodeAbort extends haxe.Exception {
  public final error:ContractDecodeError;

  public function new(error:ContractDecodeError) {
    super(error.toString());
    this.error = error;
  }
}
