#!/usr/bin/env bash
# Install README + simple launcher next to share/supertux-milestone1 data.
#
# Called from the R36S derivation after CMake install, or manually:
#
#   PREFIX=/path/to/prefix \
#   MK_R36S=/path/to/mk/r36s \
#   ./package-r36s-share.sh
#
# Required:
#   PREFIX   - install prefix (has share/supertux-milestone1/)
#   MK_R36S  - path to mk/r36s (README-R36S.txt, supertux-milestone1.sh)
set -euo pipefail

: "${PREFIX:?error: PREFIX must be the install prefix}"
: "${MK_R36S:?error: MK_R36S must point at mk/r36s}"

SHARE="$PREFIX/share/supertux-milestone1"
if [ ! -d "$SHARE" ]; then
  echo "error: expected data dir missing: $SHARE" >&2
  exit 1
fi

cp -f "$MK_R36S/README-R36S.txt" "$SHARE/README-R36S.txt"
install -m755 "$MK_R36S/supertux-milestone1.sh" "$SHARE/supertux-milestone1.sh"
echo "==> R36S share extras installed under $SHARE"
