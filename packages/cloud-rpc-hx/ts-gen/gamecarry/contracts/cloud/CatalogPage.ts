import {Register} from "../../../genes/Register.js"
import type {CatalogArchive} from "./CatalogArchive.js"

/**
 * One bounded page from the authenticated account's archive catalogue.
 */
export type CatalogPage = {
	items: CatalogArchive[],
	/**
	 * Required and nullable: null means there is no following page.
	 */
	nextCursor: string | null
}

//# sourceMappingURL=CatalogPage.ts.map
