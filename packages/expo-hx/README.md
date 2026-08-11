# Expo Haxe bindings

This package contains the product-neutral Expo host surface first proven by
GameCarry. The first version exposes only `registerRootComponent` for a
zero-property React root component.

The generated code imports Expo's official function directly. Expo remains
responsible for React Native `AppRegistry` integration and development-mode
environment setup. This package does not reproduce those host behaviors.

Expo's declarations import `@react-native/assets-registry/registry`, but React
Native 0.86.2 publishes that module as JavaScript plus Flow types. The local
declaration in `types/` mirrors the exact `PackagerAsset` record so strict
TypeScript can check Expo without `skipLibCheck`, `any`, or a broad shim.

GameCarry-specific app configuration, navigation, product copy, and handoff
policy stay in `apps/mobile`. The package remains private until stable
production evidence or a second real consumer makes extraction mechanical.
