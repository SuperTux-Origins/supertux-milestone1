# Windows (MinGW) packaging

Scripts used by the flake for flat redistributables and Wine runners.
Also usable after a manual MinGW install:

```bash
export GAME_PREFIX=/path/to/cmake-prefix
export OUT=/tmp/supertux-win
./mk/win32/scripts/package-flat.sh

export PKG=$OUT WINE=wine
./mk/win32/scripts/run-wine.sh --help

export NAME=supertux-milestone1 VERSION=0.1.5-dev ARCH_TAG=win32-x64
./mk/win32/scripts/zip-redistributable.sh
```

| Script | Role |
|--------|------|
| `package-flat.sh` | `.exe` + DLLs + `data/` at package root |
| `run-wine.sh` | Temp `WINEPREFIX`, native `SDL3.dll` preferred |
| `zip-redistributable.sh` | `name-version-archTag.zip` |

Missing `.exe`, DLLs, or `share/supertux-milestone1` fails the package step.
