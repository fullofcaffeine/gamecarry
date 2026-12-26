import {Register} from "../../../genes/Register.js"

/**
 * Bounded request for one page of verified cloud archive metadata.
 */
export type CatalogInput = {
	/**
	 * Required and nullable: null starts at the first page.
	 */
	cursor: string | null,
	/**
	 * Number of records requested, from 1 through 100.
	 */
	limit: number
}

//# sourceMappingURL=CatalogInput.ts.map
