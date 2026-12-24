# Third-party notices

GameCarry is licensed under `GPL-3.0-only`. See [LICENSE](LICENSE). This
repository also contains code from other projects. That code keeps its own
license. This page gives each notice and its source.

The texts below are exact copies from the installed packages.

## Where third-party code is in this repository

Two packages commit the JavaScript and TypeScript that the Haxe compiler
generates:

- `packages/cloud-rpc-hx/classic-gen/` and `packages/cloud-rpc-hx/ts-gen/`
- `packages/minecraft-bedrock-hx/classic-gen/`

The compiler writes the parts of each library that the program uses into these
folders. As a result, the folders contain compiled code from three projects:

| Generated folders and files                                                                                       | Project                    |
| ----------------------------------------------------------------------------------------------------------------- | -------------------------- |
| `haxe/`, `js/`, `EReg`, `HxOverrides`, `Reflect`, `Std`, `StdTypes`, `StringBuf`, `StringTools`, and `Type` files | Haxe standard library      |
| `genes/`                                                                                                          | Genes (`genes-ts`) runtime |
| `tink/`                                                                                                           | `tink_core`                |

The folder `vendor/genes-ts-tooling/` contains one prebuilt package archive from
the Genes project.

## Haxe standard library

- Version: 4.3.7
- Source: <https://github.com/HaxeFoundation/haxe>
- License: MIT
- Notice from the "Haxe Standard Library MIT License" section of `LICENSE.txt`
  in the Haxe 4.3.7 distribution:

```text
Copyright (C)2005-2016 Haxe Foundation

Permission is hereby granted, free of charge, to any person obtaining a
copy of this software and associated documentation files (the "Software"),
to deal in the Software without restriction, including without limitation
the rights to use, copy, modify, merge, publish, distribute, sublicense,
and/or sell copies of the Software, and to permit persons to whom the
Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
DEALINGS IN THE SOFTWARE.
```

The same file contains the GNU GPL version 2 for the Haxe compiler. This
repository contains no compiler code, so that section is not copied here.

## Genes (`genes-ts`) runtime and `@genes-ts/tooling`

- Runtime source: <https://github.com/fullofcaffeine/genes-ts>, commit
  `c9a406bd4c9308fcb806c5033b40ffb3951d3624`
- Tooling archive: `@genes-ts/tooling` 0.1.0, commit
  `19c9fb7197b38b5035ef286786dec71f74fabb2c`, recorded in
  [`vendor/genes-ts-tooling/source.lock.json`](vendor/genes-ts-tooling/source.lock.json)
- License: MIT
- Notice from `LICENSE` in the runtime source. The `LICENSE` file inside the
  tooling archive has the same text:

````text
MIT License

Copyright (c) 2019 Ben Merckx

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.```

The generated `haxe/io/Bytes` files come from a module that Genes copies from
the Haxe standard library. The Haxe notice above applies to them.

## `tink_core`

- Version: 2.1.1, from the maintained fork
  <https://github.com/fullofcaffeine/tink_core>, commit
  `b22c10614d0450b16b30bdc2727f268cfbd527af`
- Original project: <https://github.com/haxetink/tink_core>
- License: MIT
- Notice from `LICENSE` in that source:

```text
The MIT License (MIT)

Copyright (c) 2013 Juraj Kirchheim

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
the Software, and to permit persons to whom the Software is furnished to do so,
subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
````

## Other dependencies

The package manager downloads every other dependency when you install the
project. Those packages are not in this repository. Each package contains its
own license. `pnpm licenses list` prints them.

The font that supplied the letter outlines of the logo is recorded in
[`assets/brand/README.md`](assets/brand/README.md).
