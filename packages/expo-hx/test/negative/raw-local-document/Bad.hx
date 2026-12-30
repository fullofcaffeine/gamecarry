import expohx.document.DocumentTypes.LocalDocument;

class Bad {
  static function main():Void {
    new LocalDocument(
      "file:///outside/unreviewed.gpb",
      "unreviewed.gpb",
      4.0,
      "application/octet-stream",
      true
    );
  }
}
