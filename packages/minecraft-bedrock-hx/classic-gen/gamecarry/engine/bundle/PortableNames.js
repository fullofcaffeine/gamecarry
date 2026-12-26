import {StringMap} from "../../../haxe/ds/StringMap.js"
import {ContractOrdering_Fields_} from "../../contracts/ContractOrdering.js"
import {BundleManifestCodec} from "../../contracts/BundleManifestCodec.js"
import {HxOverrides} from "../../../HxOverrides.js"
import {Register} from "../../../genes/Register.js"

const $global = Register.$global

/**
 * Why a path cannot join the other paths of one folder.
 */
export const PortableNameProblem =
Register.hxEnums()["gamecarry.engine.bundle.PortableNameProblem"] =
{
	__ename__: "gamecarry.engine.bundle.PortableNameProblem",
	/**
	 * The text is no valid relative path. It can be a host path, so it is not repeated.
	 */
	NotRelative: {_hx_name: "NotRelative", _hx_index: 0, __enum__: "gamecarry.engine.bundle.PortableNameProblem"},
	/**
	 * The same path occurs twice, or it is a file and a folder.
	 */
	Repeated: Object.assign((path) => ({_hx_index: 1, __enum__: "gamecarry.engine.bundle.PortableNameProblem", "path": path}), {_hx_name: "Repeated", __params__: ["path"]}),
	/**
	 * Another name differs only in letter case.
	 */
	Collision: Object.assign((path) => ({_hx_index: 2, __enum__: "gamecarry.engine.bundle.PortableNameProblem", "path": path}), {_hx_name: "Collision", __params__: ["path"]})
}
PortableNameProblem.__constructs__ = [PortableNameProblem.NotRelative, PortableNameProblem.Repeated, PortableNameProblem.Collision]
PortableNameProblem.__empty_constructs__ = [PortableNameProblem.NotRelative]

/**
 * Every name in one folder, in one map.
 *
 * Some systems treat `Save` and `save` as one name. A folder that needs both can
 * lose data on such a system, for two files, two folders, or one of each. A
 * file also names its parent folders, so the map contains them too.
 */
export const PortableNames = Register.hxClasses()["gamecarry.engine.bundle.PortableNames"] =
class PortableNames extends Register.inherits() {
	[Register.new]() {
		this.count = 0;
		this.owners = new StringMap();
	}
	addFile(path) {
		return this.add(path, false);
	}

	/**
	 * The same folder can come from the folder list and from each of its files.
	 */
	addFolder(path) {
		return this.add(path, true);
	}

	/**
	 * Every folder, in an order that has each parent before its children.
	 */
	folders() {
		const _g = [];
		const owner = this.owners.iterator();
		while (owner.hasNext()) {
			const owner1 = owner.next();
			if (owner1.isFolder) {
				_g.push(owner1.path);
			};
		};
		const result = _g;
		result.sort(ContractOrdering_Fields_.compareStrings);
		return result;
	}
	add(path, isFolder) {
		const _g = BundleManifestCodec.archivePathAlias(path);
		switch (_g._hx_index) {
			case 0:
				const alias = _g.value;
				const owner = this.owners.get(alias);
				if (owner != null && owner.path == path) {
					if (isFolder && owner.isFolder) {
						return null;
					} else {
						return PortableNameProblem.Repeated(path);
					};
				};
				const end = path.lastIndexOf("/");
				const parentProblem = (end < 0) ? null : this.addFolder(HxOverrides.substr(path, 0, end));
				if (parentProblem != null) {
					return parentProblem;
				};
				if (owner != null) {
					return PortableNameProblem.Collision(path);
				};
				const v = {"path": path, "isFolder": isFolder};
				this.owners.set(alias, v);
				this.count++;
				return null;
				break
			case 1:
				const _g1 = _g.error;
				return PortableNameProblem.NotRelative;
				break
		};
	}
	static get __name__() {
		return "gamecarry.engine.bundle.PortableNames"
	}
	get __class__() {
		return PortableNames
	}
}
PortableNames.prototype.owners = null;
PortableNames.prototype.count = null;

//# sourceMappingURL=PortableNames.js.map
