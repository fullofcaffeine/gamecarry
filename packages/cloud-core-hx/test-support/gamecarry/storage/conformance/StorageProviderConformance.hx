package gamecarry.storage.conformance;

import gamecarry.storage.StorageError;
import gamecarry.storage.StorageError.RetryAdvice;
import gamecarry.storage.StorageError.StorageErrorCode;
import gamecarry.storage.StorageProvider;
import gamecarry.storage.StorageReadSession;
import gamecarry.storage.StorageTypes.FinalizeAtomicity;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.StorageTypes.StorageProviderCapabilities;
import js.lib.Promise;
import tink.Chunk;
import tink.core.Outcome;

typedef StorageProviderConformanceExpectations = {
  final providerId:String;
  final finalizeAtomicity:FinalizeAtomicity;
}

/**
 * Verifies the shared behavioral contract for one GameCarry storage adapter.
 *
 * Why: a local adapter and a cloud adapter can use different native APIs, but
 * the engine must observe the same create-only publication and streaming
 * rules. A fixture must give this suite an isolated, initially empty provider
 * namespace. Native setup, credentials, paths, and cleanup stay outside this
 * provider-neutral test.
 */
function verifyStorageProvider(
  provider:StorageProvider,
  expected:StorageProviderConformanceExpectations
):Promise<StorageAck> {
  final capabilities = provider.capabilities();
  checkCapabilities(capabilities, expected);

  return expect(provider.list({includeFinal: true, includePartial: true})).then(objects -> {
    assert(objects.length == 0, "The conformance fixture must start with an empty provider namespace.");
    return expect(provider.capacity());
  }).then(capacity -> {
    final availableBytes = capacity.availableBytes;
    final totalBytes = capacity.totalBytes;
    if (availableBytes != null)
      assertCanonicalBytes(availableBytes, "availableBytes");
    if (totalBytes != null)
      assertCanonicalBytes(totalBytes, "totalBytes");
    return expectFailure(
      provider.create({finalName: "../escape.gpb", expectedSizeBytes: null}),
      InvalidRequest,
      Never
    );
  }).then(_ -> verifyRoundTrip(provider, capabilities)).then(_ -> verifyCreateOnlyCollision(provider, expected.finalizeAtomicity))
    .then(_ -> verifyPartialDeletion(provider));
}

private function verifyRoundTrip(
  provider:StorageProvider,
  capabilities:StorageProviderCapabilities
):Promise<StorageAck> {
  return expect(provider.create({finalName: "conformance-roundtrip.gpb", expectedSizeBytes: "11"})).then(session -> {
    assertReference(session.partial, capabilities.providerId, "conformance-roundtrip.gpb", Partial);

    return expectAnyFailure(provider.atomicFinalize(session.partial)).then(problem -> {
      assert(problem.operation == AtomicFinalize, "Publishing an open partial must fail at the finalization boundary.");
      assert(problem.providerId == capabilities.providerId, "A finalization failure must retain the provider ID.");
      return expect(session.write("hello "));
    }).then(_ -> expect(session.write("world")))
      .then(_ -> expect(session.flush()))
      .then(_ -> expect(provider.stat(session.partial)))
      .then(stat -> {
        assert(stat.sizeBytes == "11", "A partial stat must report the exact streamed byte count.");
        return expect(provider.list({includeFinal: false, includePartial: true}));
      })
      .then(partials -> {
        final expectedCount = capabilities.partialsDiscoverable ? 1 : 0;
        assert(partials.length == expectedCount, "Partial listing must match the advertised discoverability capability.");
        return expect(provider.list({includeFinal: true, includePartial: false}));
      })
      .then(finals -> {
        assert(finals.length == 0, "A partial object must not be listed as final before publication.");
        return expect(session.close());
      })
      .then(_ -> expect(session.close()))
      .then(_ -> expectFailure(session.write("late"), SessionClosed, Never))
      .then(_ -> expectFailure(session.flush(), SessionClosed, Never))
      .then(_ -> expect(provider.atomicFinalize(session.partial)))
      .then(publication -> {
        assert(publication.atomicity == capabilities.finalizeAtomicity, "Publication must report the provider's advertised atomicity.");
        assertReference(publication.object, capabilities.providerId, "conformance-roundtrip.gpb", Final);
        return expect(provider.list({includeFinal: false, includePartial: true})).then(partialsAfter -> {
          final expectedPartialCount = capabilities.partialsDiscoverable && publication.cleanupPending ? 1 : 0;
          assert(partialsAfter.length == expectedPartialCount, "The remaining partial listing must match cleanupPending.");
          return expect(provider.list({includeFinal: true, includePartial: false}));
        }).then(finalsAfter -> {
          assert(finalsAfter.length == 1, "The published object must be the only final object after the round trip.");
          return expect(provider.stat(publication.object));
        }).then(finalStat -> {
          assert(finalStat.sizeBytes == "11", "The final object must preserve the exact byte count.");
          return readAll(provider, publication.object, 4);
        }).then(contents -> {
          assert(contents == "hello world", "Bounded reads must reconstruct the streamed bytes.");
          final foreignReference:StorageObjectRef = {
            providerId: capabilities.providerId + "-foreign",
            objectId: publication.object.objectId,
            displayName: publication.object.displayName,
            state: Final
          };
          return expectFailure(provider.stat(foreignReference), InvalidReference, Never);
        }).then(_ -> expect(provider.deleteFinal(publication.object)))
          .then(_ -> expectFailure(provider.stat(publication.object), NotFound, Never))
          .then(_ -> expectFailure(provider.deleteFinal(publication.object), NotFound, Never));
      });
  });
}

private function verifyCreateOnlyCollision(
  provider:StorageProvider,
  expectedAtomicity:FinalizeAtomicity
):Promise<StorageAck> {
  return expect(provider.create({finalName: "conformance-collision.gpb", expectedSizeBytes: "5"})).then(first -> {
    return expect(provider.create({finalName: "conformance-collision.gpb", expectedSizeBytes: "6"})).then(second -> {
      return expect(first.write("first")).then(_ -> expect(first.close()))
        .then(_ -> expect(second.write("second")))
        .then(_ -> expect(second.close()))
        .then(_ -> expect(provider.atomicFinalize(first.partial)))
        .then(firstPublication -> {
          assert(firstPublication.atomicity == expectedAtomicity, "Collision setup must use the advertised finalization mode.");
          return expectFailure(provider.atomicFinalize(second.partial), AlreadyExists, AfterUserAction)
            .then(_ -> readAll(provider, firstPublication.object, 3))
            .then(contents -> {
              assert(contents == "first", "A failed collision must not replace the first published object.");
              return expect(provider.deletePartial(second.partial));
            });
        });
    });
  });
}

private function verifyPartialDeletion(provider:StorageProvider):Promise<StorageAck> {
  return expect(provider.create({finalName: "conformance-delete.gpb", expectedSizeBytes: "7"})).then(session -> {
    return expect(session.write("discard")).then(_ -> expect(session.close()))
      .then(_ -> expect(provider.deletePartial(session.partial)))
      .then(_ -> expectFailure(provider.stat(session.partial), NotFound, Never));
  });
}

private function readAll(
  provider:StorageProvider,
  object:StorageObjectRef,
  maxBytes:Int
):Promise<String>
  return expect(provider.read(object)).then(session -> readNext(session, maxBytes, []));

private function readNext(
  session:StorageReadSession,
  maxBytes:Int,
  chunks:Array<Chunk>
):Promise<String> {
  return expect(session.read(maxBytes)).then(result -> {
    if (result.endOfStream) {
      assert(result.bytes.length == 0, "The end-of-stream marker must be a zero-byte final chunk.");
      final contents = Chunk.join(chunks).toString();
      return expect(session.close()).then(_ -> expect(session.close()))
        .then(_ -> expectFailure(session.read(maxBytes), SessionClosed, Never))
        .then(_ -> Promise.resolve(contents));
    }

    assert(result.bytes.length > 0, "A non-final read must make progress.");
    assert(result.bytes.length <= maxBytes, "A read must not exceed the requested chunk size.");
    chunks.push(result.bytes);
    return readNext(session, maxBytes, chunks);
  });
}

private function checkCapabilities(
  capabilities:StorageProviderCapabilities,
  expected:StorageProviderConformanceExpectations
):Void {
  assert(capabilities.providerId == expected.providerId, "The capability record must use the fixture's provider ID.");
  assert(capabilities.canCreate, "A GameCarry storage provider must support create.");
  assert(capabilities.canRead, "A GameCarry storage provider must support read.");
  assert(capabilities.canList, "A GameCarry storage provider must support list.");
  assert(capabilities.canStat, "A GameCarry storage provider must support stat.");
  assert(capabilities.canDeletePartial, "A GameCarry storage provider must support partial cleanup.");
  assert(capabilities.canDeleteFinal, "A GameCarry storage provider must support final-object deletion.");
  assert(capabilities.streamsBytes, "A GameCarry storage provider must stream bytes.");
  assert(capabilities.finalizeAtomicity == expected.finalizeAtomicity,
    "The provider must report the expected finalization guarantee.");
  assert(capabilities.finalizeAtomicity != Unsupported, "A GameCarry storage provider must support bounded publication.");
}

private function assertReference(
  reference:StorageObjectRef,
  providerId:String,
  displayName:String,
  state:gamecarry.storage.StorageTypes.StorageObjectState
):Void {
  assert(reference.providerId == providerId, "A logical reference must retain its provider ID.");
  assert(reference.displayName == displayName, "A logical reference must retain its display name.");
  assert(reference.state == state, "A logical reference must report the expected state.");
  assert(reference.objectId != "", "A logical reference must have a provider-owned object ID.");
}

private function assertCanonicalBytes(value:String, field:String):Void
  assert(~/^(0|[1-9][0-9]*)$/.match(value), '$field must use canonical unsigned base-10 text.');

private function expect<T>(promise:StoragePromise<T>):Promise<T>
  return promise.then(result -> switch result {
    case Success(value): value;
    case Failure(problem): throw problem;
  });

private function expectAnyFailure<T>(promise:StoragePromise<T>):Promise<StorageError>
  return promise.then(result -> switch result {
    case Success(_): throw "Expected the storage operation to fail.";
    case Failure(problem): problem;
  });

private function expectFailure<T>(
  promise:StoragePromise<T>,
  code:StorageErrorCode,
  retry:RetryAdvice
):Promise<StorageAck> {
  return promise.then(result -> switch result {
    case Success(_): throw 'Expected storage failure $code.';
    case Failure(problem):
      assert(problem.code == code, 'Expected $code, got ${problem.code}.');
      assert(problem.retry == retry, 'Expected retry advice $retry, got ${problem.retry}.');
      Done;
  });
}

private function assert(condition:Bool, message:String):Void {
  if (!condition)
    throw message;
}
