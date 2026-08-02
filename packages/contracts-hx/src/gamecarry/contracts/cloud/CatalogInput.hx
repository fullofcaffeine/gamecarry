package gamecarry.contracts.cloud;

/** Bounded request for one page of verified cloud archive metadata. */
typedef CatalogInput = {
  /** Required and nullable: null starts at the first page. */
  final cursor:Null<String>;
  /** Number of records requested, from 1 through 100. */
  final limit:Int;
}
