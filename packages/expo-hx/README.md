# Expo Haxe bindings

This package contains the product-neutral Expo host surface first proven by
GameCarry. It exposes root registration and a narrow document capability built
on Expo DocumentPicker, FileSystem, Sharing, and Intent Launcher.

The generated code imports Expo's official functions directly. Expo remains
responsible for React Native `AppRegistry` integration and development-mode
environment setup. This package does not reproduce those host behaviors.

## Document capability

`ExpoDocumentCapabilities` requests one document with
`copyToCacheDirectory: true`. It creates a `LocalDocument` only after these
checks pass:

- The native result is not an inconsistent cancellation.
- Exactly one file was selected.
- The result uses a `file://` URI instead of an arbitrary path or provider URI.
- Expo FileSystem confirms that the cached copy exists.
- The selected and observed sizes are finite, whole, within the requested limit,
  and equal when both are present.

Application code cannot construct `LocalDocument`. It can pass an admitted
document back to the capability for sharing, but it cannot obtain the raw URI.
The sharing path checks `Sharing.isAvailableAsync()` before it opens the native
share sheet. Promise rejection values enter as `genes.ts.Unknown` and are
discarded at the boundary. They never enter product state or logs.

`openRead` returns a serial `DocumentReader` backed by Expo FileSystem's
read-only `FileHandle`. Each read is limited to 16 MiB. The reader rejects
concurrent reads, short files, chunks larger than requested, and bytes beyond
the admitted size. It copies native `Uint8Array` data into `haxe.io.Bytes`, so
portable Haxe verification code does not receive the mutable native buffer or
the file URI. The caller must close the reader explicitly.

The package does not decide which extension represents a GameCarry backup or
claim that a selected file is verified. MIME policy, verification, and import
decisions stay in the consuming application.

## A file from another application

`arrival(address, maximumBytes)` admits the one file that another application
sent. `address` is the address that started the application, from React Native's
`Linking`.

- A `content://` address is an "Open with" request. The host copies its content
  into the cache of the application.
- The address `<scheme>://expo-sharing` says that a share waits in Expo Sharing.
  The capability first reads the raw share, which uses no network and copies
  nothing. It refuses a text, a link, a picture, and more than one file. Only
  then does it let Expo Sharing copy the file.
- A `file:` address is refused. Only broad storage access could read it.
- Each other address gives `Nothing`.

Each value comes from another application, so it is hostile input. The name of
the file loses its folders and control characters. The copy has no size limit in
Expo. The capability measures the copy afterwards and deletes one that is too
large, so a hostile application can fill the free space for a short time.

The optional opener passed to `official` receives the provider's content URI and
media type. A missing opener or a rejected request gives `NotStarted`. The host
chooses the recipient and must limit its grant to reading that file.
`HandedOver` only reports that the host accepted the request.

`saveCopy(document)` copies the file into a folder that the person selects in
the system picker. None of these functions needs an Android permission.

## Files of the application

`AppStorage` gives access to folders in the document folder of the application.
It also has no path or URI for the caller.

```haxe
final storage = new AppStorage(new OfficialAppStorageHost());
switch storage.folder("exports") {
  case Failed(failure): // for example NoSpace
  case Done(folder):
    folder.discardUnfinished(); // files from a stopped application
    switch folder.create("report.bin") {
      case Failed(failure): // for example NameTaken
      case Done(file):
        file.append(bytes);
        // file.openRead() gives a reader to check the bytes first.
        file.finish(); // now, and not before, the name exists
    }
}
```

- A new file is in the subfolder `unfinished` until `finish` moves it. The move
  never replaces a file.
- A name is one name of at most 255 bytes, and not a path. Characters such as
  `%`, `#`, and `?` are ordinary characters.
- `AppFileReader` reads exactly the requested bytes at a position. It refuses a
  file whose size is not the admitted size.
- Every call is synchronous, as in Expo FileSystem. So the caller must read
  small blocks and give the host a turn between them.
- Expo gives no code for a full device. A failed write is `NoSpace` when less
  than 8 MiB remains, and `NativeFailure` otherwise.
- Expo has no call that forces data to the storage device. A finished file can
  be lost when the device loses power.
- On Android, Expo 57 renames the finished file in one step. Only when the
  system refuses that, Expo copies the bytes to the final name. A stop at that
  moment can leave a part of the file there. We did not see that case.

`folder.list()` gives the finished files of a folder, and `folder.remove(name)`
deletes one. The caller must not delete a file that is open.

`storage.openRead(document)` opens a selected document in the same way. The
caller must close each reader.

## Plugin containment is not document selection

`CurrentPlatformContainmentReports.expoSelectedDocument()` records
`singleSelectedDocumentOnly` for filesystem effects and
`processObservationNotProven` for process effects. A user-selected cached
document is one opaque admitted capability. It does not provide a directory
root, recursive enumeration, process observation, or publication into a game
installation.

Plugin binding therefore returns `HostUnsupported` before it opens an Expo
document or calls a native module. Supporting mobile plugin effects later
requires a separate provider-scoped tree or native module contract with its own
containment proof.

## Why Haxe owns this layer

This package does more than translate Expo names into Haxe names. It defines one
capability that portable Haxe code can use without receiving a native URI.

- Application code cannot construct `LocalDocument`.
- Closed enums require callers to handle cancellation, invalid input, and native
  errors separately.
- `DocumentReader` returns `haxe.io.Bytes`, which portable Haxe verification
  code can use on other supported hosts.
- The `ExpoDocumentHost` interface keeps official Expo calls in one small
  adapter. Deterministic tests replace only this adapter.

This structure keeps product rules out of the package. It also keeps the package
ready for extraction after real use proves the API.

## Native API contract

This package targets Expo SDK 57. The production adapter uses these official
APIs:

- [`DocumentPicker.getDocumentAsync`][expo-document-picker] selects one file.
  The adapter sets `copyToCacheDirectory: true` for immediate file access.
- [`File.info` and `File.open`][expo-file-system] inspect the copied file and
  open a read-only handle.
- [`Sharing.isAvailableAsync` and `Sharing.shareAsync`][expo-sharing] check the
  platform capability and open the native share sheet.

The Expo modules still own native user interaction and operating-system file
access. This package owns admission, bounded reading, and typed outcomes.

Expo's declarations import `@react-native/assets-registry/registry`, but React
Native 0.86.3 publishes that module as JavaScript plus Flow types. The local
declaration in `types/` mirrors the exact `PackagerAsset` record so strict
TypeScript can check Expo without `skipLibCheck`, `any`, or a broad shim.

Expo SDK 57 also refers to the global type names `FileList`, `ReadableStream`,
and `WritableStream`. React Native's non-browser library set does not declare
those three names, while adding the full DOM library conflicts with React
Native's globals. `types/expo-declaration-globals.d.ts` declares only the
missing names. It contains no fields and adds no runtime or browser behavior.

GameCarry-specific app configuration, navigation, product copy, and handoff
policy stay in `apps/mobile`. The package remains private until stable
production evidence or a second real consumer makes extraction mechanical.

[expo-document-picker]:
  https://docs.expo.dev/versions/v57.0.0/sdk/document-picker/
[expo-file-system]: https://docs.expo.dev/versions/v57.0.0/sdk/filesystem/
[expo-sharing]: https://docs.expo.dev/versions/v57.0.0/sdk/sharing/
