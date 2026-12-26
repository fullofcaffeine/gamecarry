import {EReg} from "../../EReg.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

/**
 * One admitted segment in a declarative plugin include or exclusion.
 */
export const PluginMatcherSegment =
Register.hxEnums()["gamecarry.contracts.PluginMatcherSegment"] =
{
	__ename__: "gamecarry.contracts.PluginMatcherSegment",
	LiteralSegment: Object.assign((value) => ({_hx_index: 0, __enum__: "gamecarry.contracts.PluginMatcherSegment", "value": value}), {_hx_name: "LiteralSegment", __params__: ["value"]}),
	AnyOneSegment: {_hx_name: "AnyOneSegment", _hx_index: 1, __enum__: "gamecarry.contracts.PluginMatcherSegment"},
	RecursiveSegments: {_hx_name: "RecursiveSegments", _hx_index: 2, __enum__: "gamecarry.contracts.PluginMatcherSegment"}
}
PluginMatcherSegment.__constructs__ = [PluginMatcherSegment.LiteralSegment, PluginMatcherSegment.AnyOneSegment, PluginMatcherSegment.RecursiveSegments]
PluginMatcherSegment.__empty_constructs__ = [PluginMatcherSegment.AnyOneSegment, PluginMatcherSegment.RecursiveSegments]

export const PluginMatcherParseResult =
Register.hxEnums()["gamecarry.contracts.PluginMatcherParseResult"] =
{
	__ename__: "gamecarry.contracts.PluginMatcherParseResult",
	MatcherAccepted: Object.assign((segments) => ({_hx_index: 0, __enum__: "gamecarry.contracts.PluginMatcherParseResult", "segments": segments}), {_hx_name: "MatcherAccepted", __params__: ["segments"]}),
	MatcherRejected: Object.assign((problem) => ({_hx_index: 1, __enum__: "gamecarry.contracts.PluginMatcherParseResult", "problem": problem}), {_hx_name: "MatcherRejected", __params__: ["problem"]})
}
PluginMatcherParseResult.__constructs__ = [PluginMatcherParseResult.MatcherAccepted, PluginMatcherParseResult.MatcherRejected]
PluginMatcherParseResult.__empty_constructs__ = []

/**
 * Defines the wildcard grammar shared by plugin manifests and authority plans.
 *
 * The codecs keep separate wire types and diagnostic namespaces. This parser
 * owns the common relative-path and whole-segment wildcard rules, so a valid
 * manifest matcher cannot acquire different meaning during planning.
 */
export const PluginMatcherGrammar = Register.hxClasses()["gamecarry.contracts.PluginMatcherGrammar"] =
class PluginMatcherGrammar {
	static parse(value, requireLiteralRoot) {
		if (value.indexOf("\\") >= 0) {
			return PluginMatcherGrammar.problem("path.separator", "Use forward slashes in matcher paths.");
		};
		if (value.indexOf(String.fromCodePoint(0)) >= 0) {
			return PluginMatcherGrammar.problem("path.nul", "A matcher path must not contain a NUL byte.");
		};
		if (value.startsWith("/") || new EReg("^[A-Za-z]:", "").match(value) || value.startsWith("//")) {
			return PluginMatcherGrammar.problem("path.absolute", "A matcher path must be relative to its logical root.");
		};
		const raw = value.split("/");
		let _g = 0;
		while (_g < raw.length) {
			const segment = raw[_g];
			++_g;
			if (segment.length == 0 || segment == "." || segment == "..") {
				return PluginMatcherGrammar.problem("path.traversal", "A matcher path must not contain empty, current, or parent segments.");
			};
			if (segment.indexOf(":") >= 0) {
				return PluginMatcherGrammar.problem("path.alternate-stream", "A matcher segment must not contain a colon.");
			};
			if (segment.endsWith(".") || segment.endsWith(" ")) {
				return PluginMatcherGrammar.problem("path.trailing-alias", "A matcher segment must not end with a dot or space.");
			};
			if (PluginMatcherGrammar.WINDOWS_DEVICE.match(segment)) {
				return PluginMatcherGrammar.problem("path.device-name", "A matcher segment must not use a Windows device name.");
			};
		};
		if (value == "*" || value == "**" || value == "**/*") {
			return PluginMatcherGrammar.problem("path.over-broad", "A matcher must not select an entire granted root.");
		};
		const segments = [];
		let _g1 = 0;
		const _g2 = raw.length;
		while (_g1 < _g2) {
			const index = _g1++;
			const segment = raw[index];
			if (segment == "*") {
				segments.push(PluginMatcherSegment.AnyOneSegment);
			} else if (segment == "**") {
				if (index != raw.length - 1) {
					return PluginMatcherGrammar.problem("glob.recursive-position", "The recursive segment must be the final segment.");
				};
				segments.push(PluginMatcherSegment.RecursiveSegments);
			} else {
				if (PluginMatcherGrammar.containsGlob(segment)) {
					return PluginMatcherGrammar.problem("glob.syntax", "Only whole-segment * and final ** wildcards are supported.");
				};
				segments.push(PluginMatcherSegment.LiteralSegment(segment));
			};
		};
		if (requireLiteralRoot) {
			const _g = segments[0];
			if (_g._hx_index == 0) {
				const _g1 = _g.value;
			} else {
				return PluginMatcherGrammar.problem("path.over-broad", "An include must start with a literal directory name.");
			};
		};
		return PluginMatcherParseResult.MatcherAccepted(segments);
	}
	static containsGlob(value) {
		if (!(value.indexOf("*") >= 0 || value.indexOf("?") >= 0 || value.indexOf("[") >= 0 || value.indexOf("]") >= 0 || value.indexOf("{") >= 0)) {
			return value.indexOf("}") >= 0;
		} else {
			return true;
		};
	}
	static problem(codeSuffix, message) {
		return PluginMatcherParseResult.MatcherRejected({"codeSuffix": codeSuffix, "message": message});
	}
	static get __name__() {
		return "gamecarry.contracts.PluginMatcherGrammar"
	}
	get __class__() {
		return PluginMatcherGrammar
	}
}


PluginMatcherGrammar.WINDOWS_DEVICE = new EReg("^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\\..*)?$", "i")
//# sourceMappingURL=PluginMatcherGrammar.js.map
