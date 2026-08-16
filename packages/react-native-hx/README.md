# React Native Haxe bindings

This package contains the product-neutral React Native surface first proven by
GameCarry's mobile application. It emits direct imports from `react-native`. It
adds no wrapper runtime.

The first surface is deliberately small:

- `View`, `Text`, and `Pressable`;
- the press event used by `Pressable.onPress`;
- the accessibility roles used by the proof;
- a closed subset of view and text styles; and
- `StyleSheet.create` with the caller's exact named style record.

Haxe checks this closed surface first. React Native's own TypeScript
declarations check the generated TSX again. Unsupported properties must be added
with focused Haxe and TypeScript evidence. Do not weaken the contract with
`Dynamic`, a cast, or an open style bag.

HXX treats lowercase names as native element tags. Import `Text`, `View`, and
`Pressable` with clear aliases such as `NativeText` when a name can collide with
an intrinsic tag. The alias changes only the Haxe source name. Genes still emits
the direct React Native import.

## Ownership and extraction

This package contains no GameCarry route, copy, identifier, or handoff policy.
GameCarry keeps those details in `apps/mobile`. The package remains private
while GameCarry proves the API. It can later move mechanically to an independent
Haxe package after stable production use or a second real consumer.

This package does not try to unify React Native with React DOM or Electron. They
have different component, lifecycle, event, and host contracts.
