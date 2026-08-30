# Synthetic Bedrock fixture corpus

This directory contains small, invented Minecraft Bedrock-shaped records for
GameCarry tests. The records are not exported game content. They contain no
Minecraft binaries, Marketplace content, account data, credentials, personal
paths, or bytes copied from a real installation.

The corpus is released under CC0-1.0. Its UUIDs, names, database placeholders,
and manifest contents were authored from scratch for this repository.

`corpus.json` separates observed entries from expected product meaning. The
entries model a bounded virtual `com.mojang` tree. The expected section records
the inventory, grouping, portable projection, and restore-plan decisions that
future Minecraft inventory code must produce.

The current PR validates the corpus itself. It does not claim that the future
inventory engine already exists. `GC-MC.4` will use these expected records as an
independently authored test oracle.

The cases cover:

- one complete world with embedded behavior and resource packs;
- global behavior, resource, and skin-pack families;
- duplicate pack UUID and version claims;
- malformed pack metadata and partial worlds;
- Unicode world names;
- explicit cache, log, credential-shaped, lock, and unknown-sibling policy.

All paths are logical paths inside the fixture. They are not host filesystem
paths and do not grant file access.
