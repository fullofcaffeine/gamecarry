import {Base64} from "./crypto/Base64.js"
import {Register} from "../genes/Register.js"

const $global = Register.$global

/**
 * Resource can be used to access resources that were added through the
 * `--resource file@name` command line parameter.
 *
 * Depending on their type they can be obtained as `String` through
 * `getString(name)`, or as binary data through `getBytes(name)`.
 *
 * A list of all available resource names can be obtained from `listNames()`.
 */
export const Resource = Register.hxClasses()["haxe.Resource"] =
class Resource {

	/**
	 * Retrieves the resource identified by `name` as a `String`.
	 *
	 * If `name` does not match any resource name, `null` is returned.
	 */
	static getString(name) {
		let _g = 0;
		const _g1 = Resource.content;
		while (_g < _g1.length) {
			const x = _g1[_g];
			++_g;
			if (x.name == name) {
				if (x.str != null) {
					return x.str;
				};
				const b = Base64.decode(x.data);
				return b.toString();
			};
		};
		return null;
	}
	static get __name__() {
		return "haxe.Resource"
	}
	get __class__() {
		return Resource
	}
}

;Resource.content = [{ name : "minecraft-bedrock-manifest", data : "ewogICJmb3JtYXRWZXJzaW9uIjogImdhbWVjYXJyeS5wbHVnaW5AMSIsCiAgImlkIjogImdhbWVjYXJyeS5taW5lY3JhZnQtYmVkcm9jayIsCiAgInZlcnNpb24iOiAiMC4xLjAiLAogICJnYW1lIjogewogICAgImlkIjogIm1pbmVjcmFmdC1iZWRyb2NrIiwKICAgICJkaXNwbGF5TmFtZSI6ICJNaW5lY3JhZnQgQmVkcm9jayIsCiAgICAicHVibGlzaGVyIjogIk1vamFuZyBTdHVkaW9zIiwKICAgICJlZGl0aW9ucyI6IFsiY3VycmVudC1nZGsiXQogIH0sCiAgImVuZ2luZUNvbXBhdGliaWxpdHkiOiB7CiAgICAibWluaW11bSI6ICIwLjAuMCIsCiAgICAibWF4aW11bU1ham9yIjogMQogIH0sCiAgImNhcGFiaWxpdGllcyI6IFsKICAgICJrbm93bl9mb2xkZXIucmVzb2x2ZSIsCiAgICAiZmlsZXN5c3RlbS5lbnVtZXJhdGUiLAogICAgImZpbGVzeXN0ZW0ucmVhZCIKICBdLAogICJpbnN0YWxsYXRpb25zIjogWwogICAgewogICAgICAiaWQiOiAid2luZG93cy1jdXJyZW50LWdkayIsCiAgICAgICJwbGF0Zm9ybSI6ICJ3aW5kb3dzIiwKICAgICAgImVkaXRpb24iOiAiY3VycmVudC1nZGsiLAogICAgICAicm9vdHMiOiBbCiAgICAgICAgewogICAgICAgICAgImlkIjogInJvYW1pbmctcHJvZmlsZSIsCiAgICAgICAgICAibG9jYXRvciI6IHsKICAgICAgICAgICAgImtpbmQiOiAia25vd25Gb2xkZXIiLAogICAgICAgICAgICAibmFtZSI6ICJyb2FtaW5nQXBwRGF0YSIsCiAgICAgICAgICAgICJyZWxhdGl2ZVBhdGgiOiAiTWluZWNyYWZ0IEJlZHJvY2siCiAgICAgICAgICB9CiAgICAgICAgfQogICAgICBdLAogICAgICAicHJlY29uZGl0aW9ucyI6IFtdCiAgICB9CiAgXSwKICAiYXJ0aWZhY3RSdWxlcyI6IFsKICAgIHsKICAgICAgImlkIjogImluc3RhbGxhdGlvbi1yb290cyIsCiAgICAgICJyb290SWQiOiAicm9hbWluZy1wcm9maWxlIiwKICAgICAgImluY2x1ZGVzIjogWyJ1c2Vycy8qKiJdLAogICAgICAiZXhjbHVkZXMiOiBbXSwKICAgICAgImtpbmQiOiAiaW5zdGFsbGF0aW9uLnJvb3QiLAogICAgICAicG9ydGFiaWxpdHkiOiAic2FtZUluc3RhbGxhdGlvbiIsCiAgICAgICJzZW5zaXRpdml0eSI6ICJwZXJzb25hbCIsCiAgICAgICJncm91cGluZyI6IHsgImtpbmQiOiAiZWFjaE1hdGNoIiB9LAogICAgICAidHJhbnNmb3JtcyI6IFt7ICJpZCI6ICJpZGVudGl0eSIgfV0sCiAgICAgICJyZXN0b3JlVGFyZ2V0cyI6IFtdLAogICAgICAicHJlY29uZGl0aW9ucyI6IFtdCiAgICB9CiAgXSwKICAiZXh0ZW5zaW9ucyI6IHsKICAgICJnYW1lY2FycnkubWluZWNyYWZ0LmRpc2NvdmVyeSI6IHsKICAgICAgImF1dGhvcml0eSI6ICJyZWFkLW9ubHkgYm91bmRlZCBpbnN0YWxsYXRpb24gZGlzY292ZXJ5IgogICAgfQogIH0KfQo"}]

//# sourceMappingURL=Resource.js.map