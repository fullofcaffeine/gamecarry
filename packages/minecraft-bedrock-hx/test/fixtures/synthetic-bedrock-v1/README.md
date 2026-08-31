# Synthetic Bedrock fixture corpus

This directory contains small, invented Minecraft Bedrock-shaped records for
GameCarry tests. The records are not exported game content. They contain no
Minecraft binaries, Marketplace content, account data, credentials, personal
paths, or bytes copied from a real installation.

The corpus is released under CC0-1.0. Its UUIDs, names, database placeholders,
manifest contents, localization text, and 64×64 PNG were authored from scratch
for this repository.

`corpus.json` separates observed entries from expected product meaning. The
entries model a bounded virtual `com.mojang` tree. The expected section records
the inventory, grouping, portable projection, and restore-plan decisions that
future Minecraft inventory code must produce.

Each expected inventory record cites its observed paths. It also states the
exact byte count. It states the parsed UUID and version when the source provides
them. This evidence prevents a future inventory implementation from inventing an
artifact that has no matching fixture entry.

The current PR validates the corpus itself. It does not claim that the future
inventory engine already exists. `GC-MC.4` will use these expected records as an
independently authored test oracle.

The cases cover:

- one complete world with embedded behavior and resource packs
- global behavior, resource, and skin-pack families
- duplicate pack UUID and version claims
- malformed pack metadata and partial worlds
- Unicode world names
- explicit cache, log, credential-shaped, lock, and unknown-sibling policy.

All paths are logical paths inside the fixture. They are not host filesystem
paths and do not grant file access.

The invented manifest shapes follow Microsoft's public Bedrock references:

- [behavior and resource pack manifests](https://learn.microsoft.com/en-us/minecraft/creator/reference/content/manifestreference/packmanifestdocument?view=minecraft-bedrock-stable)
- [skin pack files and metadata](https://learn.microsoft.com/en-us/minecraft/creator/documents/packagingaskinpack?view=minecraft-bedrock-stable)
