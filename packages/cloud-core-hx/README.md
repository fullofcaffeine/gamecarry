# Provider-neutral storage port

This package defines the storage boundary used by GameCarry's engine. It knows
how to stream bytes through logical provider references, but it never receives a
local filesystem path, cloud URL, OAuth token, Electron handle, or Expo URI.

## Why operations resolve to a typed result

A rejected JavaScript promise can contain anything. Callers would have to parse
platform messages such as `EACCES` or compare cloud-SDK exception classes.
Instead, every operation resolves to either a value or `StorageError`:

```haxe
store.stat(reference).then(result -> switch result {
  case Success(stat): trace(stat.sizeBytes);
  case Failure(error): trace('${error.code}: ${error.retry}');
});
```

The error says whether a retry is useful: immediately, with backoff, after user
action, after space is freed, or never. It deliberately excludes raw native
errors and paths because those can reveal usernames, mounted shares, or provider
details in logs and receipts.

## What atomic finalization means

`atomicFinalize` publishes a closed partial under its final logical name only
when that final object does not already exist. It never silently overwrites. The
reported atomicity describes whether readers can observe a half-published
object; it does not replace the bundle engine's independent integrity check.

The in-memory provider lives under `test/` because it is a test capability, not
a production storage backend. Core tests can inject failures and exercise the
port without obtaining filesystem or network authority.
