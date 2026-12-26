# GameCarry application UI foundation

> **The visual direction changed.** [The Shelf design](shelf/README.md) replaces
> the colors, layout, and mockups on this page. The product status language
> still applies. The desktop application uses the Shelf design. The mobile
> application and the web page still use the older look.

## Why this exists

The first React proof looked like an editorial product page. That was useful for
proving Genes and React, but it was the wrong shape for an application people
will use repeatedly on desktop and mobile.

The replacement is a **calm field console**: a practical archive workspace with
warm low-glare surfaces, a compact graphite shell, green for completed local
proof, and amber for a handoff that still needs confirmation. The distinctive
element is the chain-of-custody view. It answers the product's most important
questions without making the user decode a technical log:

1. Where was this archive created?
2. Did its bytes pass verification?
3. Where was it sent?
4. Has the destination confirmed it?

## Selected mockups

- [Desktop application reference](./mockups/gamecarry-app-desktop-v1.png)

A desktop reference and a mobile reference were generated with the built-in
image-generation workflow and then translated into semantic Haxe and CSS. They
are not runtime assets and are not used as screenshots in the application. The
mobile reference image is no longer in the repository.

The generation brief requested a polished local-first archive utility with:

- graphite navigation, warm chalk work surfaces, mineral green proof states, and
  amber pending handoffs;
- the same Minecraft Bedrock archive, three worlds, 1.8 GB, source device, and
  Pixel 9 destination in both layouts;
- a desktop rail/table/activity composition and a touch-oriented mobile
  bottom-navigation/activity composition;
- no landing-page hero, generic analytics charts, glass effects, decorative
  gradients, or marketing layout.

## Product status language

These words are product contracts, not interchangeable visual badges.

| State                | What GameCarry may claim                                                | What it must not imply                                            |
| -------------------- | ----------------------------------------------------------------------- | ----------------------------------------------------------------- |
| Created              | A complete candidate archive was produced locally.                      | That integrity passed or another device received it.              |
| Verified locally     | Size, digest, and required local checks passed.                         | That it was sent, restored, or accepted elsewhere.                |
| Sent                 | The complete archive reached the named destination.                     | That the destination imported or verified it.                     |
| Confirmed on device  | The receiving user or device acknowledged the handoff.                  | That a game restore succeeded unless restore checks also passed.  |
| Restored and checked | Restore completed and its target-specific checks passed.                | That every unrelated game or destination is healthy.              |
| Account-managed      | Profile, quota, billing, or the GameCarry Cloud catalog owns this fact. | That a paid account is required for local or third-party storage. |

Green means a named check completed. Amber means a truthful next step is still
pending; it is not automatically an error. Red is reserved for a failed or
unsafe operation and is intentionally absent from the healthy reference state.

## What is shared across shells

| Concern                     | Shared authority                                | Desktop web / Electron                  | Expo mobile                                  |
| --------------------------- | ----------------------------------------------- | --------------------------------------- | -------------------------------------------- |
| Archive and handoff facts   | Target-neutral Haxe view models                 | Consumes them                           | Consumes them                                |
| Status vocabulary           | Target-neutral Haxe contract and product copy   | Same terms                              | Same terms                                   |
| Colors, spacing, type scale | Semantic design-token names and reviewed values | CSS custom properties                   | React Native theme values                    |
| Navigation destinations     | Product information architecture                | Persistent rail and command bar         | Bottom navigation and native stacks          |
| Archive list                | Same logical rows and actions                   | Table at wide widths                    | Activity/list rows                           |
| Focus and input             | Accessibility intent                            | Keyboard focus, pointer, reduced motion | Touch targets, screen reader, platform focus |
| Privileged operations       | Typed host capability adapters                  | Electron host bridge when required      | Expo/native adapter when required            |

The public landing page is a separate web entry. It may share tokens and brand
language, but it does not import this app shell. The limited signed-in cloud
companion may reuse web primitives where appropriate, but it must not pretend a
browser can perform privileged local backup or restore.

## Token direction

The reference implementation starts with semantic CSS custom properties:

- `--graphite` and `--graphite-deep`: navigation and operational chrome;
- `--chalk`, `--paper`, and `--paper-deep`: low-glare work surfaces;
- `--green`: a completed named proof;
- `--amber`: an incomplete but healthy handoff;
- `--blue`: a restore-specific informational state;
- `--focus`: a high-visibility keyboard focus ring;
- `--line` and `--line-strong`: structure without card-heavy shadows.

Token names describe purpose rather than a specific component. If Expo needs a
different physical value for contrast or platform convention, it can map the
same semantic role without importing CSS.

## Component and extraction rule

GameCarry owns the current Haxe React composition. Radix and shadcn/ui may teach
us useful interaction and open-code patterns, but TypeScript component source
must not become a second product authority beside Haxe.

Do not extract `shadcnhx` or another shared package from this one screen. Bead
`gc-d5s.1.13` requires a second real consumer and an inventory of repeated
primitives before choosing local copying, a Haxe facade, or a registry-shaped
package.

The public landing page is now that second token consumer. It justified one
small extraction—`@gamecarry/design-tokens`—containing semantic CSS custom
properties only. Page layouts, Haxe React components, desktop navigation, and
interactive state remain with their owning applications. This is evidence for
shared visual language, not evidence that one universal web/mobile component
tree would be sound.

## Accessibility baseline

- A skip link reaches the workspace.
- Desktop and mobile navigation have distinct accessible names.
- The current destination uses `aria-current`.
- The verification result is a polite live region.
- Primary controls meet the 44-pixel touch-target floor.
- Keyboard focus remains visibly distinct from hover.
- Reduced-motion preference disables smooth scrolling and transition motion.
- Narrow layouts replace the table with a list and must not overflow
  horizontally.
