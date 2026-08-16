package gamecarry.cloud.rpc.test;

import gamecarry.cloud.rpc.RpcSchema;
import gamecarry.cloud.rpc.RpcValidationFailure;
import gamecarry.cloud.rpc.schema.CatalogInputRpcSchema;
import gamecarry.cloud.rpc.schema.CatalogPageRpcSchema;
import gamecarry.cloud.rpc.schema.DeleteArchiveInputRpcSchema;
import gamecarry.cloud.rpc.schema.DeleteArchiveReceiptRpcSchema;
import gamecarry.cloud.rpc.schema.RpcApplicationErrorRpcSchema;
import gamecarry.contracts.cloud.CatalogArchive;
import gamecarry.contracts.cloud.CatalogInput;
import gamecarry.contracts.cloud.CatalogPage;
import gamecarry.contracts.cloud.DeleteArchiveInput;
import gamecarry.contracts.cloud.DeleteArchiveReceipt;
import gamecarry.contracts.cloud.DeleteArchiveReceiptVersion;
import gamecarry.contracts.cloud.RpcApplicationError;
import gamecarry.contracts.cloud.RpcErrorCode;
import gamecarry.contracts.cloud.RpcErrorFormatVersion;
import gamecarry.contracts.cloud.RpcRetry;
import genes.Register;
import genes.ts.Unknown;
import tink.core.Outcome;

class Main {
  static inline final DIGEST = "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
  static inline final IDEMPOTENCY_KEY = "550e8400-e29b-41d4-a716-446655440000";

  static function main():Void {
    catalogInputCases();
    catalogPageCases();
    deleteInputCases();
    deleteReceiptCases();
    applicationErrorCases();
    hostileObjectCases();
    trace("Verified explicit bounded cloud RPC schemas.");
  }

  static function catalogInputCases():Void {
    final schema = CatalogInputRpcSchema.instance;
    final first = expectSuccess(schema.decode(raw({cursor: null, limit: 1})), "catalogue first-page input");
    assert(first.cursor == null && first.limit == 1, "catalogue input retains null and lower limit");
    expectSuccess(schema.decode(raw({cursor: "next-page", limit: 100})), "catalogue upper limit");

    expectFailureAt(schema.decode(raw({limit: 25})), "field.required", "$.cursor", "missing required nullable cursor");
    expectFailureAt(schema.decode(raw({cursor: null, limit: 0})), "field.integer", "$.limit", "zero limit");
    expectFailureAt(schema.decode(raw({cursor: null, limit: 101})), "field.integer", "$.limit", "oversized limit");
    expectFailureAt(
      schema.decode(Unknown.fromBoundary(js.Syntax.code("({ cursor: null, limit: 1.5 })"))),
      "field.integer",
      "$.limit",
      "fractional limit"
    );
    expectFailureAt(
      schema.decode(Unknown.fromBoundary(js.Syntax.code("({ cursor: null, limit: NaN })"))),
      "field.integer",
      "$.limit",
      "NaN limit"
    );
    expectFailureAt(
      schema.decode(Unknown.fromBoundary(js.Syntax.code("({ cursor: null, limit: Infinity })"))),
      "field.integer",
      "$.limit",
      "infinite limit"
    );
    expectFailureAt(
      schema.decode(raw({cursor: repeat("c", 513), limit: 1})),
      "field.string",
      "$.cursor",
      "oversized cursor"
    );

    final locallyInvalid:CatalogInput = {cursor: null, limit: 0};
    expectFailureAt(schema.encode(locallyInvalid), "field.integer", "$.limit", "locally invalid typed input");

    final localWithExtension:CatalogInput = Register.unsafeCast(Unknown.fromBoundary(
      js.Syntax.code("({ cursor: null, limit: 2, future: 'strip me' })")
    ));
    final encoded = expectSuccess(schema.encode(localWithExtension), "locally encoded input with a runtime extension");
    assert(!js.Syntax.code("Object.prototype.hasOwnProperty.call({0}, 'future')", encoded),
      "encoding returns the reconstructed known-field record");

    final extension = expectSuccess(
      schema.decode(Unknown.fromBoundary(js.Syntax.code("({ cursor: null, limit: 2, future: 'ignored' })"))),
      "additive unknown catalogue field"
    );
    assert(!js.Syntax.code("Object.prototype.hasOwnProperty.call({0}, 'future')", extension),
      "unknown input fields do not enter the trusted record");
  }

  static function catalogPageCases():Void {
    final schema = CatalogPageRpcSchema.instance;
    final page:CatalogPage = {items: makeArchives(100), nextCursor: null};
    final decoded = expectSuccess(schema.decode(raw(page)), "catalogue page at item bound");
    assert(decoded.items.length == 100, "catalogue page retains every bounded item");

    expectFailureAt(
      schema.decode(raw({items: makeArchives(101), nextCursor: null})),
      "field.array",
      "$.items",
      "catalogue page above item bound"
    );

    final inconsistentLengthReads = {value: 0};
    final inconsistentLength = Unknown.fromBoundary(js.Syntax.code("({ items: new Proxy([{0}], { get(target, name, receiver) { if (name === 'length') { {1}.value += 1; return {1}.value === 1 ? 1 : 101; } return Reflect.get(target, name, receiver); } }), nextCursor: null })",
      archive("1"), inconsistentLengthReads));
    final stableProxyPage = expectSuccess(schema.decode(inconsistentLength), "descriptor-admitted array proxy");
    assert(inconsistentLengthReads.value == 0, "array validation never reads length through a proxy get trap");
    assert(stableProxyPage.items.length == 1, "array validation iterates only the descriptor-admitted length");

    final accessorElementReads = {value: 0};
    final accessorElement = Unknown.fromBoundary(js.Syntax.code("(() => { const items = [null]; Object.defineProperty(items, '0', { enumerable: true, configurable: true, get() { {0}.value += 1; return {1}; } }); return { items, nextCursor: null }; })()",
      accessorElementReads, archive("1")));
    expectFailureAt(schema.decode(accessorElement), "field.unsafe-property", "$.items[0]", "array accessor element");
    assert(accessorElementReads.value == 0, "array validation never invokes an own accessor element");

    final inheritedElementReads = {value: 0};
    final inheritedElement = Unknown.fromBoundary(js.Syntax.code("(() => { const items = [null]; delete items[0]; const prototype = Object.create(Array.prototype); Object.defineProperty(prototype, '0', { configurable: true, get() { {0}.value += 1; return {1}; } }); Object.setPrototypeOf(items, prototype); return { items, nextCursor: null }; })()",
      inheritedElementReads, archive("1")));
    expectFailureAt(schema.decode(inheritedElement), "field.array-item", "$.items[0]", "sparse inherited array element");
    assert(inheritedElementReads.value == 0, "array validation never invokes an inherited accessor element");

    final descriptorProxy = Unknown.fromBoundary(js.Syntax.code("({ items: new Proxy([{0}], { getOwnPropertyDescriptor(target, name) { if (name === '0') throw new Error('secret array descriptor text'); return Reflect.getOwnPropertyDescriptor(target, name); } }), nextCursor: null })",
      archive("1")));
    expectFailureAt(schema.decode(descriptorProxy), "field.unsafe-property", "$.items[0]", "throwing array descriptor proxy");

    expectFailureAt(
      schema.decode(raw({items: [{
        archiveId: "archive-1",
        manifestDigest: "SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        sizeBytes: "1",
        verifiedAt: "2026-08-01T12:34:56Z"
      }], nextCursor: null})),
      "field.digest",
      "$.items[0].manifestDigest",
      "non-canonical digest"
    );
    expectFailureAt(schema.decode(raw({items: [archive("01")], nextCursor: null})),
      "field.decimal-string", "$.items[0].sizeBytes", "leading-zero byte count");
    expectFailureAt(schema.decode(raw({items: [archive("18446744073709551616")], nextCursor: null})),
      "field.decimal-string", "$.items[0].sizeBytes", "byte count above unsigned 64-bit range");
    expectFailureAt(
      schema.decode(raw({items: [{
        archiveId: "archive-1",
        manifestDigest: DIGEST,
        sizeBytes: "1",
        verifiedAt: "2026-02-29T12:34:56Z"
      }], nextCursor: null})),
      "field.timestamp",
      "$.items[0].verifiedAt",
      "invalid calendar day"
    );

    final extended = expectSuccess(
      schema.decode(Unknown.fromBoundary(js.Syntax.code("({ items: [{ archiveId: 'archive-1', manifestDigest: {0}, sizeBytes: '1', verifiedAt: '2024-02-29T12:34:56.123Z', future: 1 }], nextCursor: null, later: true })",
        DIGEST))),
      "forward additive catalogue output"
    );
    assert(!js.Syntax.code("Object.prototype.hasOwnProperty.call({0}, 'later')", extended),
      "unknown page fields do not enter the trusted output");
    assert(!js.Syntax.code("Object.prototype.hasOwnProperty.call({0}.items[0], 'future')", extended),
      "unknown item fields do not enter the trusted output");
  }

  static function deleteInputCases():Void {
    final schema = DeleteArchiveInputRpcSchema.instance;
    final valid = deleteInput();
    expectSuccess(schema.decode(raw(valid)), "valid delete request");
    expectSuccess(schema.encode(valid), "valid locally encoded delete request");

    expectFailureAt(schema.decode(raw({
      archiveId: "archive-1",
      expectedManifestDigest: DIGEST,
      idempotencyKey: "not-a-uuid"
    })), "field.idempotency-key", "$.idempotencyKey", "malformed idempotency key");
    expectFailureAt(
      schema.decode(Unknown.fromBoundary(js.Syntax.code("({ archiveId: 'archive-1', expectedManifestDigest: {0}, idempotencyKey: {1}, archiveBase64: 'AAAA' })",
        DIGEST, IDEMPOTENCY_KEY))),
      "field.archive-bytes",
      "$.archiveBase64",
      "archive bytes in metadata RPC"
    );
  }

  static function deleteReceiptCases():Void {
    final schema = DeleteArchiveReceiptRpcSchema.instance;
    final valid = deleteReceipt();
    expectSuccess(schema.decode(raw(valid)), "valid deletion receipt");
    expectSuccess(schema.encode(valid), "valid locally encoded deletion receipt");

    expectFailureAt(
      schema.decode(Unknown.fromBoundary(js.Syntax.code("({ ...{0}, formatVersion: 'gamecarry.archive-delete-receipt@2' })",
        valid))),
      "version.major",
      "$.formatVersion",
      "unsupported receipt major"
    );
    expectFailureAt(
      schema.decode(Unknown.fromBoundary(js.Syntax.code("({ ...{0}, deleted: 'yes' })", valid))),
      "field.boolean",
      "$.deleted",
      "malformed receipt truth value"
    );
    expectFailureAt(
      schema.decode(Unknown.fromBoundary(js.Syntax.code("({ ...{0}, observedManifestDigest: 'sha256:short' })", valid))),
      "field.digest",
      "$.observedManifestDigest",
      "malformed observed receipt digest"
    );
  }

  static function applicationErrorCases():Void {
    final schema = RpcApplicationErrorRpcSchema.instance;
    final valid:RpcApplicationError = {
      formatVersion: RpcErrorFormatVersion.V1,
      code: RpcErrorCode.ArchiveNotFound,
      message: "The archive was not found.",
      retry: RpcRetry.Never,
      details: [],
      issues: []
    };
    final decoded = expectSuccess(schema.decode(raw(valid)), "safe application error");
    assert(decoded.code == RpcErrorCode.ArchiveNotFound,
      "application error keeps its declared code");
    expectSuccess(schema.encode(valid), "safe local application error");

    expectFailureAt(schema.decode(raw({
      formatVersion: "gamecarry.rpc-error@1",
      code: "PROVIDER_SECRET_FAILURE",
      message: "must not be admitted",
      retry: "never",
      details: [],
      issues: []
    })), "field.error-code", "$.code", "undeclared application code");
    expectFailureAt(schema.decode(raw({
      formatVersion: "gamecarry.rpc-error@2",
      code: "ARCHIVE_NOT_FOUND",
      message: "The archive was not found.",
      retry: "never",
      details: [],
      issues: []
    })), "version.major", "$.formatVersion", "unsupported error major");
  }

  static function hostileObjectCases():Void {
    final schema = CatalogInputRpcSchema.instance;
    for (value in [
      raw(null), raw("text"), raw(3), raw([]),
      Unknown.fromBoundary(js.Syntax.code("new Date()")),
      Unknown.fromBoundary(js.Syntax.code("new (class Input { cursor = null; limit = 1; })()"))
    ])
      expectFailureCode(schema.decode(value), "field.object", "primitive, array, Date, or class input");

    final inherited = Unknown.fromBoundary(js.Syntax.code("Object.create({ cursor: null, limit: 1 })"));
    expectFailureCode(schema.decode(inherited), "field.object", "inherited fields and custom prototype");

    final getter = Unknown.fromBoundary(js.Syntax.code("Object.defineProperties({}, { cursor: { value: null, enumerable: true }, limit: { enumerable: true, get() { throw new Error('secret getter text'); } } })"));
    expectFailureAt(schema.decode(getter), "field.unsafe-property", "$.limit", "throwing getter");

    final prototypeProxy = Unknown.fromBoundary(js.Syntax.code("new Proxy({}, { getPrototypeOf() { throw new Error('secret proxy text'); } })"));
    expectFailureCode(schema.decode(prototypeProxy), "field.object", "throwing prototype proxy");

    final descriptorProxy = Unknown.fromBoundary(js.Syntax.code("new Proxy({ cursor: null, limit: 1 }, { getOwnPropertyDescriptor(target, name) { if (name === 'limit') throw new Error('secret descriptor text'); return Reflect.getOwnPropertyDescriptor(target, name); } })"));
    expectFailureAt(schema.decode(descriptorProxy), "field.unsafe-property", "$.limit", "throwing descriptor proxy");

    final accessorSideEffects = {reads: 0};
    final accessorInput = Unknown.fromBoundary(js.Syntax.code("Object.defineProperties({}, { cursor: { value: null, enumerable: true }, limit: { enumerable: true, get() { {0}.reads += 1; return 1; } } })",
      accessorSideEffects));
    expectFailureAt(schema.decode(accessorInput), "field.unsafe-property", "$.limit", "accessor property");
    assert(accessorSideEffects.reads == 0, "validation never invokes an accessor getter");

    final nullPrototype = Unknown.fromBoundary(js.Syntax.code("Object.assign(Object.create(null), { cursor: null, limit: 1 })"));
    expectSuccess(schema.decode(nullPrototype), "null-prototype data record");
  }

  static function archive(sizeBytes:String):CatalogArchive {
    return {
      archiveId: "archive-1",
      manifestDigest: DIGEST,
      sizeBytes: sizeBytes,
      verifiedAt: "2026-08-01T12:34:56Z"
    };
  }

  static function makeArchives(count:Int):Array<CatalogArchive> {
    final result:Array<CatalogArchive> = [];
    for (index in 0...count) {
      final value = archive(Std.string(index));
      result.push({
        archiveId: 'archive-$index',
        manifestDigest: value.manifestDigest,
        sizeBytes: value.sizeBytes,
        verifiedAt: value.verifiedAt
      });
    }
    return result;
  }

  static function deleteInput():DeleteArchiveInput {
    return {
      archiveId: "archive-1",
      expectedManifestDigest: DIGEST,
      idempotencyKey: IDEMPOTENCY_KEY
    };
  }

  static function deleteReceipt():DeleteArchiveReceipt {
    return {
      formatVersion: DeleteArchiveReceiptVersion.V1,
      operationId: "operation-1",
      idempotencyKey: IDEMPOTENCY_KEY,
      archiveId: "archive-1",
      expectedManifestDigest: DIGEST,
      observedManifestDigest: DIGEST,
      deleted: true,
      finishedAt: "2026-08-01T12:35:00Z"
    };
  }

  static inline function raw<T>(value:T):Unknown
    return Unknown.fromBoundary(value);

  static function repeat(value:String, count:Int):String {
    final result = new StringBuf();
    for (_ in 0...count)
      result.add(value);
    return result.toString();
  }

  static function expectSuccess<T>(result:Outcome<T, RpcValidationFailure>, label:String):T {
    return switch result {
      case Success(value): value;
      case Failure(failure): fail('$label: unexpectedly failed: ${failure.issues[0].code} at ${failure.issues[0].path}');
    };
  }

  static function expectFailureCode<T>(result:Outcome<T, RpcValidationFailure>, code:String, label:String):Void {
    switch result {
      case Failure(failure):
        assert(failure.issues.length == 1, '$label: validation failures must stay bounded to one issue');
        assert(failure.issues[0].code == code, '$label: expected $code, got ${failure.issues[0].code}');
        assert(failure.issues[0].message.length <= 256, '$label: issue message exceeded its public bound');
      case Success(_): fail('$label: expected a validation failure');
    }
  }

  static function expectFailureAt<T>(
    result:Outcome<T, RpcValidationFailure>,
    code:String,
    path:String,
    label:String
  ):Void {
    switch result {
      case Failure(failure):
        expectFailureCode(result, code, label);
        assert(failure.issues[0].path == path, '$label: expected $path, got ${failure.issues[0].path}');
      case Success(_): fail('$label: expected a validation failure');
    }
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      fail(message);
  }

  static function fail(message:String):Dynamic
    throw message;
}
