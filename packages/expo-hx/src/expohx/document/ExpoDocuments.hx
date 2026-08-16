package expohx.document;

/** Creates the production document capability with official Expo adapters. */
@:genes.moduleFunction("official")
function official():ExpoDocumentCapabilities
  return new ExpoDocumentCapabilities(new OfficialExpoDocumentHost());
