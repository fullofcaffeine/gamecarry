# Genes × tink_cli strict-TypeScript repro

This package-neutral downstream fixture preserves the compiler/interoperability
pressure test discovered while bootstrapping GameCarry's CLI.

It intentionally contains no GameCarry domain types. The only behavior is a
`tink_cli` command routed from Haxe through Genes' TypeScript profile.

Run from the GameCarry repository root:

```sh
pnpm test:strict-diagnostics
```

That command regenerates the fixture and requires strict TypeScript to report no
diagnostics. To run the same compiler command manually:

```sh
(cd fixtures/genes/tink-cli && haxe build.hxml)
pnpm exec tsc -p fixtures/genes/tink-cli/tsconfig.json --pretty false
```

GameCarry pins Genes to the last merged commit of
[PR #348](https://github.com/fullofcaffeine/genes-ts/pull/348),
`5993901f3456b1442a66a46b89f8af0f5cdb16cd`, which is newer than release 2.9.1.
The pin includes [PR #346](https://github.com/fullofcaffeine/genes-ts/pull/346),
which corrects three `EReg` methods for strict TypeScript. The pin also includes
[PR #136](https://github.com/fullofcaffeine/genes-ts/pull/136), which makes
strict TypeScript indexed reads and updates consume exact typed decisions
without changing their JavaScript behavior. It also includes
[PR #132](https://github.com/fullofcaffeine/genes-ts/pull/132), which makes
retained nested HXX properties readable without changing their evaluation
schedule, and [PR #127](https://github.com/fullofcaffeine/genes-ts/pull/127),
which proves the canonical module-level React component used by the browser
application, and retains the reviewed Haxe 4.3.7 JavaScript stdlib override from
[PR #110](https://github.com/fullofcaffeine/genes-ts/pull/110), preserving the
official module's `-dce std` behavior from its packaged location, and includes
the direct-module-function contract from
[PR #106](https://github.com/fullofcaffeine/genes-ts/pull/106) together with the
exact enum-constructor view from
[PR #104](https://github.com/fullofcaffeine/genes-ts/pull/104) after Haxe proves
and erases a one-case match. It also includes the per-read non-null facts for
compiler-generated temporary variables from
[PR #97](https://github.com/fullofcaffeine/genes-ts/pull/97), the byte-buffer
protocol support from
[PR #95](https://github.com/fullofcaffeine/genes-ts/pull/95), the higher-order
enum-constructor fix from
[PR #94](https://github.com/fullofcaffeine/genes-ts/pull/94), the pre-emission
boundary planning introduced by
[PR #77](https://github.com/fullofcaffeine/genes-ts/pull/77) and adds explicit
generic scope for inferred static callables from
[PR #80](https://github.com/fullofcaffeine/genes-ts/pull/80). It also preserves
statement-position `Void` calls from
[PR #81](https://github.com/fullofcaffeine/genes-ts/pull/81) and safely projects
reflected class values from
[PR #83](https://github.com/fullofcaffeine/genes-ts/pull/83). PR #85 suppresses
storage-only copies of abstract instance properties from TypeScript
implementation classes. PR #89 keeps Haxe's exact JavaScript `Promise` and
`Error` externs distinct from user classes that happen to use those names. PR
#91 plans callback assignments to opaque native-host properties before
TypeScript emission. PR #92 carries Haxe's typed-catch proof across an opaque
runtime helper into strict TypeScript. PR #93 preserves the exact Haxe generic
element type when strict TypeScript checks an indexed array read.

A generic parameter is a placeholder such as `T` in `Stream<T>`. Haxe can retain
a caller's `T` while inferring an otherwise unannotated static method.
TypeScript does not give static methods an implicit generic scope, so Genes now
emits the missing method-level declaration—for example,
`static wrap<T>(...)`—from the exact typed Haxe signature. Generic syntax is
erased from JavaScript and does not change runtime behavior.

`Void` means a Haxe call has no result for its caller to consume. Genes had
previously treated every method named `shift` or `pop` like JavaScript's
built-in Array removal methods, even when a user class declared an unrelated
`shift():Void`. That changed valid Haxe:

```haxe
cursor.shift();
```

into invalid strict TypeScript:

```ts
cursor.shift() ?? null;
```

The `??` operator needs a value on its left, but a `Void` call becomes
TypeScript `void`. PR #81 now checks the Haxe compiler's exact built-in Array
owner—package, canonical module, and class identity—and emits the user call as
the intended statement:

```ts
cursor.shift();
```

Real Array results still normalize JavaScript's `undefined` to the `null`
represented by Haxe's `Null<T>` when the value is used:

```haxe
final removed:Null<String> = values.shift();
```

```ts
const removed: string | null = values.shift() ?? null;
```

PR #83 fixes a different TypeScript-only representation mismatch. A Haxe class
may define an ordinary domain method whose name overlaps with a built-in
JavaScript `Function` member:

```haxe
class Calculator {
  public static function apply(
    left:Int,
    middle:Int,
    right:Int
  ):Int {
    return left + middle + right;
  }
}
```

At runtime, the emitted `Calculator` class is still a JavaScript Function
object. Strict TypeScript nevertheless compares the class's three-argument
`apply` method with `Function.apply(thisArg, argArray?)` and rejects the class
value at Genes' generated reflection boundaries.

Genes now records that known runtime fact with a narrowly placed identity
bridge:

```ts
get __class__(): Function {
  return Register.unsafeCast<Function>(Calculator);
}

Register.setHxClass(
  "example.Calculator",
  Register.unsafeCast<Function>(Calculator)
);
```

`unsafeCast` returns the exact same constructor reference. It does not rename
the Haxe method, wrap or clone the class, perform a runtime conversion, or
weaken ordinary application code. Genes emits the bridge only for reviewed class
values whose effective static surface conflicts with `Function`, and only in
compiler-owned reflection metadata and registration.

PR #85 fixes another TypeScript representation problem. A Haxe `abstract` can
expose an instance property while using another value as its runtime storage:

```haxe
abstract Ref<T>(Array<T>) {
  public var value(get, set):T;

  function get_value():T {
    return this[0];
  }

  function set_value(next:T):T {
    return this[0] = next;
  }
}
```

Haxe reports that API to compiler macros through an internal implementation
class. The instance accessors become static helpers whose first parameter is the
erased receiver. Haxe 4.3.7 also reports a storage-shaped static property, but
does not mark it with `@:compilerGenerated`. Genes previously printed both
representations:

```ts
class Ref {
  declare static value: T;

  static get_value<T>(this1: T[]): T {
    return this1[0]!;
  }
}
```

The class itself does not declare `<T>`, so TypeScript reports
`TS2304: Cannot find name 'T'`. The generic scope belongs to the helper method,
not to a static property on the internal class.

Genes now classifies the storage-only property from the typed Haxe contract: the
owner is an abstract implementation, the property uses a Haxe accessor, and the
exact accessor helper has Haxe's compiler-owned leading `this` receiver. The
TypeScript implementation therefore keeps the executable helper and omits only
the invalid declaration:

```ts
class Ref {
  static get_value<T>(this1: T[]): T {
    return this1[0]!;
  }
}
```

A genuine user-authored static property remains emitted because its getter has
no abstract receiver. The fix does not guess from names such as `get_value`, use
`any`, delete runtime behavior, or change classic JavaScript output.

PR #89 fixes collisions between JavaScript host globals and ordinary Haxe
classes. For example, Tink defines its own `tink.core.Promise`, while this Haxe
signature refers to the JavaScript promise supplied by the host:

```haxe
static function fetchJson():js.lib.Promise<String> {
  return js.lib.Promise.resolve("ready");
}
```

The old TypeScript spelling was ambiguous inside a generated module that also
declared or imported a class named `Promise`:

```ts
static fetchJson(): Promise<string> {
  return Promise.resolve("ready");
}
```

TypeScript could bind both occurrences to the user class instead of the
JavaScript built-in. That produced errors such as “Type `Promise` is not
generic” and “Expected 0 type arguments.” Genes now carries the exact Haxe
extern identity through dependency planning and emits:

```ts
static fetchJson(): globalThis.Promise<string> {
  return globalThis.Promise.resolve("ready");
}
```

The same rule applies to the exact JavaScript `Error` extern, including Haxe's
standard `haxe.Exception` runtime superclass:

```haxe
class AppException extends haxe.Exception {}
```

```ts
export class AppException extends (
  Register.inherits(() => globalThis.Error, true)
  as typeof globalThis.Error
) {
  // ...
}
```

`globalThis` does not create, wrap, or cast a value. It simply tells TypeScript
which existing global constructor Haxe meant. Genes applies this rule from exact
compiler identities—not from the text `Promise` or `Error`—so a user-authored
class with either name remains a normal user type. Classic JavaScript also
retains its established output; the qualification is needed only by the
TypeScript name resolver.

PR #91 fixes a callback boundary between Haxe's browser externs and TypeScript's
DOM declarations. An extern is Haxe's typed description of an API implemented by
the JavaScript host—in this case, the browser's `FileReader`. Tink assigns an
error handler that receives a Haxe `js.lib.Error`:

```haxe
final reader = new js.html.FileReader();

reader.onerror = function(error:js.lib.Error):Void {
  report(error.message);
};
```

Haxe 4.3.7 accepts that assignment. TypeScript's DOM library, however, declares
`FileReader.onerror` as a function receiving `ProgressEvent<FileReader>`.
Printing the Haxe function directly therefore produced `TS2322`:

```ts
reader.onerror = function (error: globalThis.Error): void {
  report(error.message);
};
```

The generated program is not inventing an incompatible Haxe assignment here: the
Haxe compiler already checked and accepted the source against its own
`FileReader` extern. The mismatch appears only when the same host API is checked
again against TypeScript's independently maintained DOM declaration.

Genes now plans that exact native-host property boundary before it allocates
imports, then preserves the Haxe function while telling TypeScript to use the
property's own callback type:

```ts
reader.onerror = Register.unsafeCast<typeof reader.onerror>(function (
  error: globalThis.Error,
): void {
  report(error.message);
});
```

`typeof reader.onerror` is a TypeScript type query; it does not read the
property or evaluate `reader` at runtime. `Register.unsafeCast<T>(value)` is
also a runtime identity operation: it returns the same function object without
wrapping, cloning, or converting it. Its only purpose here is to record the
conversion Haxe already approved at this compiler-owned host boundary.

The rule deliberately fails closed. It requires an exact native `js.*` extern,
an opaque Haxe function property, a function-literal right-hand side, and a
stable non-null local receiver. It does not apply to user-owned properties,
arbitrary call receivers, nullable receivers, or fields whose
`@:ts.type`/`@:genes.type` metadata explicitly overrides their emitted
TypeScript type. Those controls keep a browser-interop exception from becoming a
general way to hide ordinary application type errors.

PR #92 fixes a different loss of type information in Haxe's generated catch
control flow. Haxe lets source code catch an enum with a precise type:

```haxe
try {
  read();
} catch (error:haxe.io.Error) {
  recover(error);
}
```

Haxe lowers multiple typed catch clauses to one broad JavaScript value. It then
uses its `Boot.__instanceof` runtime helper to choose the matching arm:

```ts
const raw: {} | null | undefined = Exception.caught(caught).unwrap();

if (Boot.__instanceof(raw, Error)) {
  const error: Error = raw; // TS2322 before PR #92
}
```

The runtime guard is correct, but TypeScript sees the helper as an ordinary
function returning `boolean`. Unlike JavaScript's built-in `instanceof`
operator, that return type does not tell TypeScript that `raw` has been narrowed
to `Error`.

Genes now records the exact relationship while the typed Haxe tree is still
available and emits:

```ts
if (Boot.__instanceof(raw, Error)) {
  const error: Error = Register.unsafeCast<Error>(raw);
}
```

The assertion is allowed only for Haxe's immediate typed-catch binding: the
broad value must come from the exact `haxe.Exception.caught(...).unwrap()`
sequence, the condition must call the compiler-owned `js.Boot.__instanceof`
field, the checked and initialized locals must have the same compiler identity,
and the binding type must exactly match the guard target. Genes does not search
later statements because a called closure could replace the captured value
without an assignment appearing at the call site.

As at the callback boundary, `Register.unsafeCast<T>` returns the same
JavaScript value without conversion. Haxe's existing guard still decides whether
the branch runs. Native `instanceof` catches remain direct because TypeScript
already understands them; different variables or types, nested functions, and
any statement before the binding receive no assertion.

PR #93 fixes a type that became accidentally narrower while Genes printed an
ordinary generic array read. Haxe gives `values[0]` the declared element type
`T`:

```haxe
static function first<T>(values:Array<T>):T {
  return values[0];
}
```

With TypeScript's `noUncheckedIndexedAccess` option, the equivalent JavaScript
read initially has type `T | undefined`, because an index might be outside the
array. Genes used to remove that extra possibility with `!`:

```ts
static first<T>(values: T[]): T {
  return values[0]!;
}
```

The subtle problem is that TypeScript defines `value!` as
`NonNullable<typeof value>`. It removes not only the `undefined` introduced by
strict index checking, but also any `null` legitimately contained in the
caller's `T`. The expression therefore has type `NonNullable<T>`, not Haxe's
exact `T`.

That narrower type escaped into Tink's nested generic inference. Haxe had typed
both branches below as the same invariant generic value:

```haxe
return Converted(matched
  ? InvariantFactory.single(values[0])
  : fallback);
```

The old output caused `single(...)` to infer `InvariantValue<NonNullable<T>>`,
which strict TypeScript could not combine with `InvariantValue<T>`:

```ts
// Old: the indexed expression is accidentally narrower than Haxe's T.
return InferenceResult.Converted<T>(
  matched ? InvariantFactory.single(values[0]!) : fallback,
);
```

Genes now restores the exact type Haxe already checked:

```ts
// New: generic inference continues with the authored T.
return InferenceResult.Converted<T>(
  matched ? InvariantFactory.single(values[0] as T) : fallback,
);
```

`as T` is compile-time-only TypeScript syntax. It does not validate, convert,
clone, or wrap the JavaScript value, and it does not evaluate the receiver or
index twice. If `T` includes `null`, a real `null` remains `null`.

The compiler rule is deliberately narrow. It applies only when the complete Haxe
result is exactly a bare type parameter. Concrete non-null reads retain `!`;
`Array<Null<T>>` reads retain `?? null`; explicit `Undefinable<T>` reads retain
`undefined`; assignment targets and classic JavaScript output remain unchanged.
Resolved lazy or monomorphic compiler wrappers are reduced to the canonical type
parameter before printing, while unresolved or unexpectedly deep wrappers fail
closed instead of becoming `any`.

PR #94 fixes another place where Haxe knows more than TypeScript's local generic
inference. A generic enum constructor can be passed as a function value:

```haxe
enum Choice<A, B> {
  Left(value:A);
  Right(value:B);
}

return first(
  map(left, Choice.Left),
  map(right, Choice.Right)
);
```

Haxe checks each constructor against the complete function type expected by
`map`. It therefore knows that both mapped results are `Choice<A, B>`, even
though `Left` carries no `B` value and `Right` carries no `A` value.

The old generated TypeScript lost that destination information:

```ts
return first(map(left, Choice.Left), map(right, Choice.Right));
```

TypeScript inferred the missing parameter of `Left` as `never`, producing
`Choice<A, never>`, and did the mirror image for `Right`. Tink's `Future.either`
then failed with `TS2345` when strict TypeScript compared the two invariant
generic results.

Genes now plans the exact enum application from Haxe's typed tree before it
allocates imports and emits:

```ts
return first(map(left, Choice.Left<A, B>), map(right, Choice.Right<A, B>));
```

`Choice.Left<A, B>` still denotes the same constructor function. The type
arguments disappear from JavaScript: they do not call the constructor, add a
wrapper, perform a cast, or change runtime behavior. They only preserve generic
information that Haxe had already checked.

The rule deliberately requires literal callable type identity. Nullable or
optional parameters, a child-class parameter in place of its parent, unresolved
types, `Dynamic`, unrelated functions, and general function variance do not
qualify. Those unsupported cases remain visible to strict TypeScript instead of
being hidden by a broad compatibility rule.

PR #95 models a small runtime protocol shared by Haxe's `Bytes` class and
hxnodejs. A runtime protocol is an agreement about properties that JavaScript
code reads or writes even though those properties are not part of the public
TypeScript library declaration. In this case, `hxBytes`, `bytes`, and
`bufferValue` cache converted views so repeated byte access can reuse an
existing object.

For example, Haxe's standard library stores an `ArrayBuffer` or `Uint8Array`
inside a private `Bytes` field and then reuses a cached typed view:

```haxe
// Simplified from haxe.io.Bytes.
private var b:BytesData;

public static function ofData(data:BytesData):Bytes {
  if (data.hxBytes != null)
    return data.hxBytes;

  final bytes = new Bytes(data.byteLength, data);
  data.hxBytes = bytes;
  return bytes;
}
```

JavaScript permits those cache properties to be added dynamically. The generated
JavaScript therefore has the intended runtime behavior:

```js
if (data.hxBytes != null) return data.hxBytes;

const bytes = new Bytes(data.byteLength, data);
data.hxBytes = bytes;
return bytes;
```

Strict TypeScript needs two extra pieces of information that JavaScript does
not: the cache properties exist, and a present `hxBytes` value at this exact
boundary is a `Bytes` object. Genes now supplies optional global declarations
and a compile-time-only identity bridge:

```ts
interface ArrayBuffer {
  hxBytes?: object;
  bytes?: Uint8Array;
}

interface Uint8Array {
  bufferValue?: ArrayBuffer | Uint8Array;
  hxBytes?: object;
  bytes?: Uint8Array;
}

if (data.hxBytes != null) return Register.unsafeCast<Bytes>(data.hxBytes);
```

`Register.unsafeCast<T>(value)` returns the same JavaScript value unchanged. It
does not inspect, convert, clone, or validate the value. Its type argument tells
TypeScript the exact fact that the already-typed Haxe operation established; the
helper does not make an otherwise unsafe value safe.

That is why PR #95 does not assert every property named `hxBytes`, `bytes`, or
`bufferValue`. It recognizes the exact Haxe standard-library owner and field:
`Bytes.ofData` for the `hxBytes` cache and the typed private `Bytes.b` storage
for `bufferValue`. It also recognizes hxnodejs's exact
`Buffer.Helper.bytesOfBuffer` prototype construction, but only when the local
binding has not been reassigned. User classes with the same property names,
fresh buffers with no cached view, and reassigned locals remain ordinary
strict-TypeScript errors.

One limitation is intentionally still visible. `Bytes.fastGet` is an inline Haxe
helper:

```haxe
public static inline function fastGet(bytes:Bytes, index:Int):Int {
  return bytes.getData().bytes[index];
}
```

Inlining removes the `Bytes.fastGet` call before Genes receives the typed tree.
Genes sees only a general property chain:

```ts
return bytes.getData().bytes[index];
```

At that point it cannot prove that `.bytes` belongs to the trusted Haxe/hxnodejs
cache protocol rather than an unrelated optional property. Adding a broad
non-null assertion would also hide a real fresh-buffer failure:

```ts
const fresh = new ArrayBuffer(8);
fresh.bytes[0]; // Correctly remains an error: no cache initialized `bytes`.
```

PR #95 therefore fixes only the boundaries backed by surviving typed identity.
The six `Bytes.fastGet`-style warnings remained visible at that compiler layer.
The maintained `tink_chunk` fix documented below resolves them at their real
owner by preserving the initialized `Bytes` value instead of asking Genes to
reconstruct an erased library invariant.

PR #97 fixes a nullable temporary without pretending that the temporary is
non-null everywhere. A temporary is a local variable introduced by the Haxe
compiler while it simplifies source code. Its declaration can permit `null`
because the value is nullable at some points in the function, while Haxe's typed
tree can prove that one particular read is non-null.

The relevant Tink source shape is equivalent to this simplified Haxe:

```haxe
var changed:Null<SignalTrigger<ProgressStatus<T>>> = this._changed;

if (changed != null) {
  changed.handlers.invoke(ProgressStatus.InProgress(progress));
}
```

Haxe checks the read inside the `if` branch as non-null. After Haxe inlined and
lowered the real code, however, the generated local declaration still needed to
remain nullable. Genes previously preserved only that declaration type:

```ts
const _this: SignalTrigger<ProgressStatus<T>> | null = this._changed;

// Old output: TS18047, because TypeScript no longer sees Haxe's proof.
_this.handlers.invoke(ProgressStatus.InProgress<T>(progress));
```

Genes now records the type of the exact local-read expression before emission
and prints TypeScript's native non-null assertion only on that read:

```ts
const _this: SignalTrigger<ProgressStatus<T>> | null = this._changed;

// New output: the declaration stays honest; only this proven read is non-null.
_this!.handlers.invoke(ProgressStatus.InProgress<T>(progress));
```

In TypeScript, the postfix `!` means “this expression is non-null at this
location.” It is compile-time syntax, not a JavaScript runtime check. Both the
old and new TypeScript therefore produce the same JavaScript:

```js
const _this = this._changed;
_this.handlers.invoke(ProgressStatus.InProgress(progress));
```

This form is more idiomatic than wrapping the receiver in a general
`Register.unsafeCast<SignalTrigger<...>>(_this)`: TypeScript already has a
dedicated operator for a per-read non-null fact. `Register.unsafeCast` remains
reserved for reviewed Haxe-to-TypeScript interoperability boundaries that cannot
be expressed directly.

The rule is deliberately exact. Genes requires the original typed local-read
node, a declaration with one outer Haxe `Null`, and a read type equal to the
declaration type after removing only that outer `Null`. It rejects `Dynamic`,
unknown or unresolved compiler types, unrelated inner generic differences, and
assignment targets. A direct assignment such as `_this = next` stays plain,
while a proven receiver in `_this!.field = next` can retain its read fact.
Dedicated type-query emission also prevents the assertion from leaking into
invalid syntax such as `typeof _this!.onerror`.

## Genes-owned JavaScript stdlib overlay: `Bytes.toHex`

Before [Genes PR #108](https://github.com/fullofcaffeine/genes-ts/pull/108), the
final two diagnostics came from a type inferred inside Haxe 4.3.7's JavaScript
standard library.

`String.charCodeAt` returns `Null<Int>` because an arbitrary string index can be
out of bounds. `Bytes.toHex`, however, reads the fixed hexadecimal alphabet only
at indices from `0` through `str.length - 1`, so every value added to its lookup
table is an `Int`:

```haxe
var chars = [];
var str = "0123456789abcdef";

for (i in 0...str.length)
  chars.push(str.charCodeAt(i));
```

Without an element annotation, Haxe infers `chars` as `Array<Null<Int>>`. Later,
`StringBuf.addChar(c:Int)` and `String.fromCharCode(code:Int)` are inlined. By
the time Genes receives the final typed tree, those `Int` parameter boundaries
have been replaced by a raw JavaScript template whose placeholder is `Dynamic`.
Genes therefore emits the nullable type it can still prove:

```ts
const chars: (number | null)[] = [];

// Old output: TS2345 at both calls.
s_b += String.fromCodePoint(chars[c >> 4] ?? null);
s_b += String.fromCodePoint(chars[c & 15] ?? null);
```

Genes must not guess that the placeholder expects `number` from strings such as
`"String.fromCharCode"` or `"String.fromCodePoint({0})"`. Application code can
copy those strings through `untyped` raw syntax, but copied text is not a typed
Haxe contract and must not activate a compiler-owned assertion.

The semantic fix belongs where the lookup-table invariant is established:

```haxe
var chars:Array<Int> = [];
```

That annotation preserves an ordinary, authenticated Haxe boundary at
`Array<Int>.push`. Genes already knows how to render that accepted boundary:

```ts
const chars: number[] = [];

chars.push(Register.unsafeCast<number>(HxOverrides.cca(str, i)));

s_b += String.fromCodePoint(chars[c >> 4]!);
s_b += String.fromCodePoint(chars[c & 15]!);
```

`Register.unsafeCast<number>` is a runtime identity helper: it returns the same
value once, without conversion or validation. Here it records the exact
`Null<Int>`-to-`Int` call boundary accepted by Haxe. The later postfix `!`
expresses the narrower TypeScript fact that each indexed entry exists; the
array's declared element type is already `number`.

The type-only Haxe annotation leaves classic JavaScript byte-for-byte unchanged:

```js
const chars = [];
chars.push(HxOverrides.cca(str, i));
s_b += String.fromCodePoint(chars[c >> 4]);
s_b += String.fromCodePoint(chars[c & 15]);
```

### Why the file is `src/haxe/io/Bytes.js.hx`

Genes has two output profiles: readable TypeScript and classic JavaScript. Both
profiles still ask Haxe to type the program as the JavaScript target. TypeScript
is a Genes output format; it is not a separate Haxe target named `ts`.

Haxe therefore selects the target-specific module:

```text
src/haxe/io/Bytes.js.hx
```

It would not select `Bytes.ts.hx`. The normal `-lib genes-ts` classpath places
Genes' source before Haxe's standard library, so this file replaces only the
JavaScript-target `haxe.io.Bytes` module. GameCarry does not add an `_std`
directory, a custom classpath, or a patched Haxe binary.

The override contains Haxe 4.3.7's complete JavaScript `Bytes` source with one
reviewed semantic change:

```diff
-var chars = [];
+var chars:Array<Int> = [];
```

Keeping the complete module is required by Haxe's module lookup: source files
replace modules as a unit. Genes makes that version-sensitive copy auditable
instead of pretending it is maintenance-free:

- `config/stdlib-overrides.json` records the official Haxe repository, release,
  Git revision, source hash, formatter version, local hash, and declared edit;
- the stdlib gate authenticates the exact upstream Git object, applies only the
  declared edit, and compares the complete formatted file byte-for-byte;
- every packaged `src/**/*.js.hx` override must appear in the manifest, so a
  future `src/String.js.hx` cannot bypass the provenance gate;
- the release test installs the generated Genes archive into an isolated Haxelib
  repository and compiles a consumer using only `-lib genes-ts`.

If Haxe changes `Bytes.js.hx`, the gate fails closed. A contributor must review
the new upstream source and deliberately update the manifest rather than
silently carrying an old copy forward.

### Preserving `-dce std` outside Haxe's stdlib directory

Haxe's `-dce std` mode normally removes unused fields from classes whose source
file lives in one of Haxe's official standard-library directories. Once Genes
packages the same `Bytes.js.hx` file on its own library classpath, that path
evidence is no longer present. Haxe would conservatively keep the whole class,
including unused `Bytes.fastGet`:

```ts
static fastGet(b: ArrayBuffer, pos: number): number {
  return b.bytes[pos]!; // TS18048: b.bytes may be undefined
}
```

That diagnostic is real when application code explicitly asks for `fastGet`;
Genes must not silence it with a cast. It is irrelevant to this fixture when the
method is unused, though, and the official stdlib copy would have removed the
method. The overlay therefore carries Haxe's class-level DCE metadata:

```haxe
@:dce
@:coreApi
class Bytes {
  // Haxe 4.3.7 JavaScript implementation, plus the typed toHex table.
}
```

`@:dce` does not delete the class or change runtime behavior by itself. It tells
Haxe that field-level dead-code elimination is allowed even though the copied
source now lives outside Haxe's built-in stdlib path. Genes tests both sides of
that contract: an ordinary consumer using `-dce std` omits unused `fastGet`,
while a negative fixture that calls it retains the method and still reports the
known strict-TypeScript problem. This preserves useful errors instead of hiding
them.

### What Genes borrowed from Reflaxe

Reflaxe compilers for targets such as Go, Rust, Ruby, Elixir, and OCaml helped
establish the ownership principle: a compiler may ship target-specific standard
library modules when its target contract needs them. Their targets run through
Haxe's `cross` platform and commonly use `_std` source packaged as `.cross.hx`.

Genes borrowed that principle, plus the need for target scoping, provenance,
drift checks, runtime parity, and installed-package tests. It did not copy the
`.cross.hx` packaging mechanism because Genes remains on Haxe's native `js`
platform. Using Haxe's existing `.js.hx` selection is smaller and more honest:
the correction applies to exactly the standard library Genes actually types.

### Downstream result

GameCarry pins the last merged commit of PR #348,
`5993901f3456b1442a66a46b89f8af0f5cdb16cd`, through Lix. The package still
contains the PR #110 stdlib correction exercised here: PR #108 first changes the
strict fixture from exactly two diagnostics to zero by removing only the two
`haxe/io/Bytes.ts` `TS2345` reports. PR #110 then preserves that clean result
under ordinary `-dce std`: because the copied module no longer lives in Haxe's
built-in stdlib directory, it carries class-level `@:dce` so unused fields are
still eliminated. Without that metadata, an unused `Bytes.fastGet` was retained
and exposed an unrelated `TS18048` diagnostic. The fixture now fails if any
strict TypeScript diagnostic returns. Classic JavaScript remains byte-for-byte
equal, and the runtime hex vectors remain unchanged.

Across the earlier compiler pins, Haxe generation succeeds, the boundary cases
covered by PR #77 remain fixed, and all three `NodejsStream` generic-scope
diagnostics are gone. All seven statement-position `Void` diagnostics are also
gone. The four reflection classes exposed by this fixture no longer produce
their paired `TS2322` and `TS2345` diagnostics. The four abstract implementation
properties (`Future.status`, `Pair.a`, `Pair.b`, and `Ref.value`) no longer
produce `TS2304`. Host-global qualification removes six more diagnostics from
generated `tink.core.Promise` and `tink.core.Error`: three `TS2315`, one
`TS2558`, and two `TS2740` reports. The native-host callback plan removes the
single `FileReader.onerror` `TS2322` report without changing any other
diagnostic. The typed-catch plan removes the two `TS2322` reports in Tink
`InputSource` and `OutputSink`. Exact generic array projection removes four
`StreamObject<NonNullable<T>, Q>` diagnostics from Tink's conditional stream
construction without suppressing any other report. Higher-order enum
instantiation removes the single `Future.either` `TS2345` report without
changing any other diagnostic. The byte-buffer protocol support removes five
more diagnostics without weakening the six inlined cache reads described above.
Exact temporary-read projection removes the single `tink/core/Progress.ts`
`TS18047` report without changing any other diagnostic. Exact erased-match enum
payload planning removes the single `tink/io/Source.ts` `TS2339` report. Before
the maintained dependency fixes described below, strict TypeScript reported 15
diagnostics in independent compiler/interoperability clusters.

## Merged Genes fix: an enum match Haxe proves and erases

The previous pin exposed a diagnostic from a match that Haxe had already proved
safe. Tink's ideal source can fail with neither a safety error nor a quality
error, so this `Reduction` application can only be `Reduced`:

```haxe
static public function all(s:IdealSource):Future<Chunk>
  return Source.concatAll(s).map(function(o) return switch o {
    case Reduced(chunk): chunk;
  });
```

Haxe uses the generic parameters `Noise, Noise` to rule out the two failure
constructors. It then optimizes away the one-case switch. The final typed tree
still names the exact `Reduced` constructor and its `result` payload, but the
old TypeScript output no longer contains the discriminant check:

```ts
// Old output: TS2339 because Reduction is still emitted as a full union.
const chunk: ChunkObject = o.result;
```

Genes must preserve the full public union—other applications can contain the
failure variants. The narrow fix is therefore attached to this exact typed
payload occurrence:

```ts
const chunk: ChunkObject =
  Register.unsafeCast<
    Reduction.Reduced<ChunkObject, Noise, Noise, ChunkObject>
  >(o).result;
```

The assertion does not claim that arbitrary `result` properties are safe. Haxe's
typed `TEnumParameter` node supplies the exact receiver enum, constructor
identity, payload index, and result type. Genes verifies those facts before
import bindings are allocated. A Dynamic receiver, invalid payload index,
same-named constructor from another enum, or unresolved type receives no
decision.

`Register.unsafeCast` evaluates `o` once and returns it unchanged. Classic
JavaScript therefore keeps the original direct read:

```js
const chunk = o.result;
```

An ordinary match that Haxe does not erase remains more idiomatic still:

```ts
switch (o._hx_index) {
  case 2: {
    const chunk: ChunkObject = o.result;
    return chunk;
  }
}
```

TypeScript understands that literal discriminator and needs no assertion. Genes
tracks the exact receiver and constructor index so it does not add a redundant
cast inside such a switch.

The isolated branch first reduced the official Haxe 4.3.7 fixture from exactly
16 diagnostics to exactly 15 and removed only `tink/io/Source.ts`'s `TS2339`.
Genes PR #104 then passed independent review and the complete protected CI
matrix before merging as `6912bf6ecde484fa2a922f070783df99dcb30f56`. GameCarry
then pinned that merge through Lix. Regeneration with the official dependency
releases reproduced the same exact 15-diagnostic result: both Haxe-owned
`Bytes.toHex` errors and every other independent cluster remained visible.

## Direct module functions use exact JavaScript bindings

[Genes PR #106](https://github.com/fullofcaffeine/genes-ts/pull/106) adds an
explicit, function-only representation option. Haxe presents a source-module
function to a custom generator as a static field on a compiler-created owner.
With `@:genes.moduleFunction`, Genes can now preserve the authored API as a
genuine ESM function:

```haxe
@:genes.moduleFunction("describe")
function describe():String {
  return "ready";
}
```

```ts
export function describe(): string {
  return 'ready';
}
```

```js
export function describe() {
  return 'ready';
}
```

The compiler plans the exact Haxe owner and field before imports and local
aliases are finalized. Aliasable imports and Haxe locals yield to the selected
module binding, lazy imports retain separate callback-local and namespace-export
names, and an `extern` declaration fails closed because it has no body Genes can
emit. This avoids deriving meaning from generated strings and preserves
evaluation order.

This pin does not enable direct module values. A function declaration does not
execute its body, while `const value = expression` executes immediately and
introduces JavaScript temporal-dead-zone rules. That separate feature remains
deliberately deferred rather than being backed by a broad effect analyzer.

PR #106 passed a bounded independent closure review and the complete hosted
matrix before merging as `98a51bdb7a5a1e31002b9ba47855d41905ea48ef`. GameCarry
pins that authoritative merge commit through Lix; it never consumes the unmerged
feature branch.

## Maintained exact-release dependency fixes

Three of those 15 diagnostics came from library code that bypassed an available
typed API. These are not Genes rules: the fixes live in GameCarry-maintained
forks, and each maintained branch starts from the exact published release
GameCarry declares.

### NodePrompt uses the typed standard-input stream

`tink_cli 0.5.1` opened standard input through an unchecked method even though
the same function already registered its event handler on `process.stdin`:

```haxe
// Before
var stdin = untyped process.openStdin();
process.stdin.on('data', function(buf:Buffer) {
  // ...
});

// After
var stdin = process.stdin;
stdin.on('data', function(buf:Buffer) {
  // ...
});
```

The old code made Genes preserve the unchecked call:

```ts
const stdin = process.openStdin(); // TS2339
```

The maintained fix generates the ordinary Node API:

```ts
const stdin: IReadable = process.stdin;
stdin.on('data', (buf: globalThis.Buffer) => {
  // ...
});
```

The exact `tink_cli 0.5.1` tag commit is
`1278ad2a34fd5e2403e414aefe09bb938d0c8825`. The maintained change was reviewed
in
[fullofcaffeine/tink_cli#2](https://github.com/fullofcaffeine/tink_cli/pull/2),
merged as `fde3159ce0a3e8f2d5f2cb24ca0a4fab61960dcc`, and passed all 85
assertions again from that authoritative merge.

### WrappedWritable uses a typed zero-copy conversion

`tink_io 0.9.0` tried to avoid copying a Node buffer by reading a private field
through `untyped`:

```haxe
// Before
var buf =
  if (Buffer.isBuffer(untyped chunk.buffer)) untyped chunk.buffer;
  else Buffer.hxFromBytes(chunk.toBytes());
```

That produced two invalid TypeScript property reads because the general
`ChunkObject` interface does not declare `.buffer`:

```ts
if (Buffer.isBuffer(chunk.buffer)) {
  // TS2339
  buf = chunk.buffer; // TS2339
}
```

The responsibility is now split between the libraries that own it. `tink_chunk`
checks whether the value is its concrete `BufferChunk` and returns the existing
buffer in that branch; `tink_io` only requests the public conversion:

```haxe
// tink_chunk 0.4.0
if (Std.isOfType(this, tink.chunk.nodejs.BufferChunk))
  return (cast this : tink.chunk.nodejs.BufferChunk).toBuffer();

return js.node.Buffer.hxFromBytes(this.toBytes());

// tink_io 0.9.0
var buf:Buffer = chunk;
```

Genes can express that typed ownership as idiomatic TypeScript narrowing:

```ts
let buf: globalThis.Buffer;
if (chunk instanceof BufferChunk) {
  buf = chunk.buffer;
} else {
  buf = Buffer.from(/* the public Bytes representation */);
}
```

The release provenance is:

- `tink_chunk 0.4.0` starts from `d58e35ce6985a9e40e76a9771e8eee30c6efa5aa`; the
  maintained [PR #2](https://github.com/fullofcaffeine/tink_chunk/pull/2) merged
  as `daaf682871273f6e5269b560baa12bfca30391b3` and passed 44,560 assertions
  from that exact merge.
- `tink_io 0.9.0` starts from `406900053d727131ed1689f6cfa061ecc220f5a4`; the
  maintained [PR #2](https://github.com/fullofcaffeine/tink_io/pull/2) merged as
  `66ae3d8f909184384648ff268bde34b5d7f26a42`. Its focused Node test mounts the
  authoritative `tink_chunk` merge and proves that `WrappedWritable` passes the
  same buffer object, with the same payload, to a real `PassThrough` stream.
  [PR #3](https://github.com/fullofcaffeine/tink_io/pull/3) builds on that
  reviewed release branch and merges as
  `6004cfe12d0f66d28487c1264732af5b52a1f981`.

The complete `tink_io 0.9.0` Node suite still encounters its pre-existing
`PipeTest.empty` `ENOENT` failure on both the untouched release tag and the
maintained branch. The focused PR documentation records that limitation rather
than presenting the suite as green.

With all three reviewed Tink merge commits pinned through Lix, regeneration
reduces the fixture from exactly 15 to exactly 12 diagnostics. The only removed
reports are `NodePrompt`'s one `process.openStdin` error and `WrappedWritable`'s
two `.buffer` errors.

### BlobSource validates its selected FileReader mode

The browser `FileReader.result` property covers every read mode, so its public
type is `String | ArrayBuffer | null`. `BlobSource` always calls
`readAsArrayBuffer`, but previously passed the broad property directly to
`Bytes.ofData`:

```haxe
reader.onload = function() {
  var chunk:Chunk = Bytes.ofData(reader.result);
}
```

Strict TypeScript correctly rejected the generated call because not every
possible `FileReader.result` is an `ArrayBuffer`. The library now checks the
mode-specific runtime contract at the point where it owns that knowledge:

```haxe
var result = reader.result;
if(Std.isOfType(result, js.lib.ArrayBuffer)) {
  var arrayBuffer:js.lib.ArrayBuffer = cast result;
  var chunk:Chunk = Bytes.ofData(arrayBuffer);
  // Continue the existing stream.
} else {
  cb(Fail(Error.withData(
    'Expected $name to load as an ArrayBuffer',
    result
  )));
}
```

Genes emits the check as ordinary TypeScript narrowing:

```ts
const result: string | ArrayBuffer | null = reader.result;
if (result instanceof ArrayBuffer) {
  const arrayBuffer: ArrayBuffer = result;
  const chunk = Bytes.ofData(arrayBuffer);
}
```

The value is read once. Successful browser reads produce the same bytes; an
unexpected host value now becomes a Tink failure instead of crossing an
unchecked boundary. The maintained browser lane passed all 64 assertions, and
pinning PR #3 changes the strict fixture exactly `4 → 3`, removing only the
`BlobSource.ts` diagnostic.

### Signal owns its dead singleton without incompatible static hiding

`AlreadyDisposed` and its private `Disposed` subclass both stored a singleton
under the static name `INST`, but the fields intentionally had different Haxe
types:

```haxe
class AlreadyDisposed {
  static public final INST:OwnedDisposable = new AlreadyDisposed();
}

private class Disposed extends AlreadyDisposed {
  static public var INST(default, null):Signal<Dynamic> = new Disposed();
}
```

Haxe accepts this as **static hiding**: `AlreadyDisposed.INST` and
`Disposed.INST` are two separately selected fields. It is not polymorphic
overriding—Haxe does not permit `override static`. JavaScript can execute the
same hiding because the subclass constructor may own a same-named property.
TypeScript adds a stricter rule: the complete `typeof Disposed` class object
must remain usable as `typeof AlreadyDisposed`, so the unrelated `INST` types
correctly produced `TS2417`.

The maintained source first removed the collision, then made the ownership
explicit. `Signal.dead()` now owns the one value it returns:

```haxe
abstract Signal<T>(SignalObject<T>) {
  static final DEAD:Signal<Dynamic> = new Disposed();

  static public function dead<X>():Signal<X>
    return cast DEAD;
}

private class Disposed extends AlreadyDisposed
  implements SignalObject<Dynamic> {

  public function new()
    super();
}
```

Generated TypeScript has no conflicting child static:

```ts
class AlreadyDisposed {
  static INST: OwnedDisposable;
}

class Disposed extends AlreadyDisposed {
  // No INST or SIGNAL static.
}

class Signal {
  declare static DEAD: SignalObject<any>;

  static dead<X>(): SignalObject<X> {
    return Signal.DEAD;
  }
}

Signal.DEAD = new Disposed();
```

This resembles Java and C#, where class statics can also be hidden rather than
virtually overridden. C# can require the author to state intentional hiding with
`new`. Rust and Go avoid this exact class-static inheritance question: Rust uses
type-associated items and traits without subclass inheritance, while Go uses
package declarations, embedding, and interfaces without class statics. The
detailed language comparison and primary references live in
[tink_core PR #2](https://github.com/fullofcaffeine/tink_core/pull/2).

In Haxe, `DEAD` is private and final. Current Genes implementation output does
not preserve those two modifiers, so direct TypeScript imports can see and
assign the generated `Signal.DEAD` field. That is an explicitly documented
generated-surface limitation, not a supported new API; callers continue to use
`Signal.dead()`. The previous generated internal storage was similarly
public-looking and mutable.

The public `Signal.dead()` API is unchanged. A focused regression proves that
the signal is still disposed, shared, silent, and returns no listener link. The
maintained [tink_core PR #1](https://github.com/fullofcaffeine/tink_core/pull/1)
starts from exact `2.1.1` tag commit `414a0538630f9e2b2103253f9998003ca7158ec4`,
passes 261 Node assertions, and merges as
`6dde70d2222bc31c7071a86a13e756478707d58f`. Pinning it changes the strict
fixture exactly `3 → 2`, removing only `Signal.ts` `TS2417`.

[PR #2](https://github.com/fullofcaffeine/tink_core/pull/2) then moves storage
to `Signal`, passes the same 261 assertions, receives a clean independent
exact-head code review, and merges as
`b22c10614d0450b16b30bdc2727f268cfbd527af`. Its diagnostic delta is
intentionally `2 → 2`: it improves source and generated ownership while
preserving the already-correct strict TypeScript result.

### Sys.stdin detects EOF from Node's read result

`hxnodejs 10.0.0` treated normal end-of-file as an exception with an `"EOF"`
code:

```haxe
try {
  Fs.readSync(fd, buf, 0, 1, null);
} catch (e:Dynamic) {
  if (e.code == "EOF")
    throw new Eof();
}
```

Node's contract is different: `fs.readSync` returns the number of bytes read,
and a normal EOF is a return value of `0`. Thrown values represent actual I/O
failures. Besides modeling the wrong event, the old code made strict TypeScript
reject the opaque caught value:

```ts
try {
  Fs.readSync(this.fd, buf, 0, 1, null);
} catch (e) {
  if (e.code === 'EOF') {
    // TS2339: `e` has no proven `code` property
    throw new Eof();
  }
}
```

The maintained release fix uses Node's numeric result as the proof:

```haxe
var read = try {
  Fs.readSync(fd, buf, 0, 1, null);
} catch (e:Dynamic) {
  throw Error.Custom(e);
};

if (read == 0)
  throw new Eof();
```

Genes can emit the same straightforward control flow:

```ts
let read: number;
try {
  read = Fs.readSync(this.fd, buf, 0, 1, null);
} catch (e) {
  throw Error.Custom(e);
}
if (read === 0) {
  throw new Eof();
}
```

No cast or guessed error shape is involved. `readByte()` and a non-empty
`readBytes()` report EOF normally, while `readBytes(..., len = 0)` retains its
existing `0` return value.

The exact `hxnodejs 10.0.0` tag commit is
`d74fbbc65f6c11532be11db7a4ecf93d9a21b3cd`. The maintained
[PR #1](https://github.com/fullofcaffeine/hxnodejs/pull/1) merged as
`8559bddc6182c8515c03593f9cbeddb0efdbc390`. Its focused runtime fixture checks
both read methods against empty stdin plus the zero-length edge case. Pinning
that authoritative merge reduces the strict fixture from exactly 12 to exactly
10 diagnostics and removes only the two `src-gen/Sys.ts` `TS2339` reports.

### ByteChunk keeps its typed byte owner

`tink_chunk 0.4.0` accepted an initialized `haxe.io.Bytes` object, discarded
that typed owner, and retained only its raw `BytesData`:

```haxe
var data:BytesData;

static public function of(b:Bytes):Chunk {
  var ret = new ByteChunk(b.getData(), 0, b.length);
  ret.wrapped = b;
  return (ret:ChunkObject);
}

public inline function getByte(index:Int)
  return Bytes.fastGet(data, from + index);
```

On JavaScript, the inlined fast path reads a dynamically attached cache:

```ts
return this.data.bytes[this.from + index]!;
```

That cache is genuinely optional for a general `ArrayBuffer`, so Genes cannot
honestly assert that it exists after the `Bytes.fastGet` call has been erased by
inlining. `ByteChunk.of`, however, still owns the stronger fact: the storage
started as a fully initialized `Bytes`.

The maintained library keeps that owner:

```haxe
var data:Bytes;

static public function of(b:Bytes):Chunk {
  return (new ByteChunk(b, 0, b.length) : ChunkObject);
}

public inline function getByte(index:Int)
  return data.get(from + index);
```

`Bytes.get()` still becomes one indexed typed-array read:

```ts
return this.data.b[this.from + index]!;
```

Slices share the same `Bytes` object, so there is no copy or wrapper allocation.
The lazy wrapper field and its branches disappear. A focused test mutates the
original `Bytes` and proves that the chunk and its slice observe the same
backing data on both Node and the Haxe interpreter.

The maintained [PR #3](https://github.com/fullofcaffeine/tink_chunk/pull/3)
starts from the earlier `tink_chunk` merge and lands as
`cf756d57df1fd92734edfda7989324b3d6cf5bd1`. The authoritative merge passes
44,562 Node assertions and 22,320 interpreter assertions. Pinning it changes the
strict fixture exactly `10 → 4`, removing one `ByteChunk.ts` `TS2532` and five
`ChunkCursor.ts` `TS18048` reports.

At that point the only remaining reports were the two nullable `Bytes.toHex`
scalar arguments. PR #108 removes exactly those two through the compiler-owned
stdlib overlay. PR #110 restores the overlay's official `-dce std` behavior so
unused `Bytes` fields do not introduce a new diagnostic. The fixture therefore
type-checks with zero diagnostics under the final reviewed pin.

The clean result remains guarded: do not introduce `skipLibCheck`, `ts-nocheck`,
or a GameCarry-local generated-code rewrite. A returning diagnostic must be
fixed at its semantic owner and reflected in this package-neutral fixture.
