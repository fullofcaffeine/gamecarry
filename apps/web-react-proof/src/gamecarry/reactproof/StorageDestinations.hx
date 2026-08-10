package gamecarry.reactproof;

/** Closed CSS state tokens for the three truthful destination states. */
enum abstract StorageDestinationState(String) to String {
  final Supported = "is-supported";
  final Disconnected = "is-disconnected";
  final Planned = "is-planned";
}

/**
 * Display facts for one archive destination.
 *
 * The record contains no credential, filesystem path, provider handle, or
 * mutation callback. A trusted desktop or mobile host can supply these facts
 * without giving the React renderer storage authority.
 */
typedef StorageDestinationView = {
  final name:String;
  final mark:String;
  final summary:String;
  final accountNote:String;
  final state:StorageDestinationState;
  final stateLabel:String;
}

/** The first fixed destination catalog shown by the application renderer. */
typedef StorageDestinationsView = {
  final localExternal:StorageDestinationView;
  final dropbox:StorageDestinationView;
  final googleDrive:StorageDestinationView;
  final gameCarryCloud:StorageDestinationView;
}

/**
 * Supplies safe demonstration facts until a trusted host owns live discovery.
 *
 * These values describe product support. They do not claim that a folder or
 * provider account is configured in the current browser session.
 */
@:genes.moduleFunction("defaultStorageDestinations")
function defaultStorageDestinations():StorageDestinationsView {
  return {
    localExternal: {
      name: "Local or external drive",
      mark: "LD",
      summary: "Keep verified bundles in a folder that you control.",
      accountNote: "No GameCarry account required",
      state: Supported,
      stateLabel: "Supported locally"
    },
    dropbox: {
      name: "Dropbox",
      mark: "DB",
      summary: "Use your own Dropbox account after the provider is connected.",
      accountNote: "Your provider account",
      state: Disconnected,
      stateLabel: "Not connected"
    },
    googleDrive: {
      name: "Google Drive",
      mark: "GD",
      summary: "Use your own Google account after the provider is connected.",
      accountNote: "Your provider account",
      state: Disconnected,
      stateLabel: "Not connected"
    },
    gameCarryCloud: {
      name: "GameCarry Cloud",
      mark: "GC",
      summary: "Optional managed storage for people who want it later.",
      accountNote: "Optional paid service",
      state: Planned,
      stateLabel: "Planned"
    }
  };
}
