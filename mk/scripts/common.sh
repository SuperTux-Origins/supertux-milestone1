# Shared helpers for mk/*/scripts (source from those scripts).
# Project-agnostic — no SuperTux-specific paths.

nproc_jobs() {
  echo "${NIX_BUILD_CORES:-${JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 1)}}"
}

need_cmd() {
  local c
  for c in "$@"; do
    command -v "$c" >/dev/null 2>&1 || {
      echo "error: required command not found: $c" >&2
      exit 1
    }
  done
}

require_env() {
  local v
  for v in "$@"; do
    if [ -z "${!v:-}" ]; then
      echo "error: required environment variable unset: $v" >&2
      exit 1
    fi
  done
}
