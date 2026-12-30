package expohx.document;

/** Creates the production document capability with official Expo adapters. */
@:genes.moduleFunction("official")
function official(?openFile:(address:String, mimeType:String) -> js.lib.Promise<Void>):ExpoDocumentCapabilities
  return new ExpoDocumentCapabilities(new OfficialExpoDocumentHost(openFile));
