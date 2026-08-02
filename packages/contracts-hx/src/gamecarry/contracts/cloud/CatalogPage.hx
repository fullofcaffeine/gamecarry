package gamecarry.contracts.cloud;

/** One bounded page from the authenticated account's archive catalogue. */
typedef CatalogPage = {
  final items:Array<CatalogArchive>;
  /** Required and nullable: null means there is no following page. */
  final nextCursor:Null<String>;
}
