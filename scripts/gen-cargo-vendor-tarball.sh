#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
TOPDIR="$(cd "$(dirname "$0")/.." && pwd)"
DL_DIR="${DL_DIR:-$TOPDIR/dl}"
for var in $(compgen -e); do case "$var" in CARGO_*) unset "$var" ;; esac; done
export CARGO_HOME="${TOPDIR}/staging_dir/hostpkg/cargo"
mkdir -p "${TOPDIR}/tmp"
WORK_DIR="$(mktemp -d "${TOPDIR}/tmp/gen-cargo-vendor.XXXXXX")"
OUTPUT_TMP=""
trap 'rm -rf "$WORK_DIR"; [ -z "$OUTPUT_TMP" ] || rm -f "$OUTPUT_TMP"' EXIT
die() { echo "ERROR: $*" >&2; exit 1; }
TAR=tar
tools_prepare() {
  ZSTD="${TOPDIR}/staging_dir/host/bin/zstd"
  MKHASH="${MKHASH:-${TOPDIR}/staging_dir/host/bin/mkhash}"
  [ -x "$ZSTD" ] || die "OpenWrt zstd not found at $ZSTD"
  [ -x "$MKHASH" ] || die "OpenWrt mkhash not found at $MKHASH"
  export MKHASH
}
cargo_prepare() {
  if [ -z "${CARGO:-}" ] && "${TOPDIR}/staging_dir/host/bin/cargo" --version &>/dev/null; then
    CARGO="${TOPDIR}/staging_dir/host/bin/cargo"
  fi
  [ -z "${CARGO:-}" ] || return 0
  [ -n "${RUST_CARGO_URL:-}" ] && [ -n "${RUST_CARGO_HASH:-}" ] || \
    die "No cargo in staging_dir/host and no RUST_CARGO_URL and RUST_CARGO_HASH. Set CARGO=/path/to/cargo."
  local cargo_file="${RUST_CARGO_URL##*/}"
  local flock="${TOPDIR}/staging_dir/host/bin/flock"
  [ -x "$flock" ] || die "OpenWrt flock not found at $flock"
  mkdir -p "$DL_DIR" "$(dirname "$DL_DIR")"
  "$flock" "${DL_DIR}/.${cargo_file}.flock" \
    "${TOPDIR}/scripts/download.pl" "$DL_DIR" "$cargo_file" "$RUST_CARGO_HASH" "" \
    "${RUST_CARGO_URL%/*}"
  mkdir -p "${WORK_DIR}/cargo"
  python3 -c 'import sys, tarfile; tarfile.open(sys.argv[1]).extractall(sys.argv[2])' \
    "${DL_DIR}/${cargo_file}" "${WORK_DIR}/cargo"
  CARGO="$(echo "${WORK_DIR}"/cargo/*/cargo/bin/cargo)"
}
options_parse() {
  CACHED_SOURCE="" OUTPUT="" EXPECTED_HASH="" CARGO_SUBDIR="" TOP_DIR="" WRAPS="" QUIET=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --quiet) QUIET=1; shift; continue ;;
      --cached-source|--url|--output|--subdir|--top-dir|--wraps|--dl-dir|--hash) [[ $# -ge 2 ]] || die "Missing argument for $1" ;;
      *) die "Unknown option: $1" ;;
    esac
    case "$1" in
      --cached-source) CACHED_SOURCE="$2" ;;
      --url) SOURCE_URL="$2" ;;
      --output) OUTPUT="$2" ;;
      --subdir) CARGO_SUBDIR="$2" ;;
      --top-dir) TOP_DIR="$2" ;;
      --wraps) WRAPS="$2" ;;
      --dl-dir) DL_DIR="$2" ;;
      --hash) EXPECTED_HASH="$2" ;;
    esac
    shift 2
  done
  [[ "$DL_DIR" = /* ]] || DL_DIR="${PWD}/${DL_DIR}"
  [[ -z "$OUTPUT" || "$OUTPUT" = /* ]] || OUTPUT="${PWD}/${OUTPUT}"
  [[ -z "$CACHED_SOURCE" || "$CACHED_SOURCE" = /* ]] || CACHED_SOURCE="${PWD}/${CACHED_SOURCE}"
  TOP_DIR="${TOP_DIR:-${NAME}-${VERSION}}"
  OUTFILE="${OUTPUT:-${DL_DIR}/${NAME}-${VERSION}-vendor.tar.zst}"
}
source_fetch() {
  if [[ -n "$CACHED_SOURCE" ]]; then
    [[ -f "$CACHED_SOURCE" ]] || die "Cached source not found: $CACHED_SOURCE"
    SOURCE_PATH="$CACHED_SOURCE"
    return 0
  fi
  [[ -n "$SOURCE_URL" ]] || die "No source, use --url or --cached-source"
  echo ">>> Downloading ${SOURCE_URL} ..."
  SOURCE_PATH="${WORK_DIR}/source"
  curl -fL --progress-bar -o "$SOURCE_PATH" "$SOURCE_URL"
}
archive_extract() {
  echo ">>> Extracting ..."
  mkdir -p "${WORK_DIR}/src/${TOP_DIR}"
  "$TAR" -xf "$SOURCE_PATH" -C "${WORK_DIR}/src/${TOP_DIR}" --strip-components=1
}
normalise_vendor() {
  find "$1" -name .cargo-checksum.json -exec python3 -c '
import json, sys
for path in sys.argv[1:]:
    with open(path) as f: data = json.load(f)
    data.pop("$comment", None)
    with open(path, "w") as f: f.write(json.dumps(data, sort_keys=True, separators=(",", ":")))
' {} +
}
cargo_vendor() {
  local dir="$1"
  local manifest="$2"
  local config="${dir}/.cargo/config.toml"
  [[ -f "${dir}/${manifest}" ]] || die "No ${manifest} in ${dir}"
  echo ">>> Running cargo vendor for ${manifest} in ${dir} ..."
  mkdir -p "${dir}/.cargo"
  [[ ! -s "$config" ]] || printf '\n' >> "$config"
  (cd "$dir" && "$CARGO" vendor --locked --manifest-path "$manifest" vendor >> .cargo/config.toml)
  normalise_vendor "${dir}/vendor"
  printf '\n[net]\noffline = true\n' >> "$config"
}
make_tarball() {
  local srcdir="$1" outfile="$2" hash
  mkdir -p "$(dirname "$outfile")"
  OUTPUT_TMP="$(mktemp "${outfile}.XXXXXX")"
  python3 -c '
import os, sys, tarfile
def add(tar, path):
    info = tar.gettarinfo(path, path)
    info.uid = info.gid = 0
    info.uname = info.gname = ""
    info.mtime = 0
    if info.isdir(): info.mode = 0o755
    elif info.issym(): info.mode = 0o777
    else:
        info.mode = 0o755 if info.mode & 0o111 else 0o644
    if info.isreg():
        with open(path, "rb") as f: tar.addfile(info, f)
    else: tar.addfile(info)
    if info.isdir():
        for name in sorted(os.listdir(path)): add(tar, os.path.join(path, name))
os.chdir(sys.argv[2])
with tarfile.open(fileobj=sys.stdout.buffer, mode="w|", format=tarfile.GNU_FORMAT) as tar:
    add(tar, sys.argv[1])
' "$srcdir" "${WORK_DIR}/src" | "$ZSTD" -T0 --ultra -20 > "$OUTPUT_TMP"
  hash="$("$MKHASH" sha256 "$OUTPUT_TMP")"
  [ -z "$EXPECTED_HASH" ] || [ "$EXPECTED_HASH" = skip ] || [ "$hash" = "$EXPECTED_HASH" ] || die "Hash mismatch for ${outfile}: expected $EXPECTED_HASH, got $hash"
  chmod 0644 "$OUTPUT_TMP"
  mv -f "$OUTPUT_TMP" "$outfile"
  OUTPUT_TMP=""
}
result_print() {
  [[ $QUIET -eq 0 ]] || return 0
  echo ""; echo "Done: ${OUTFILE}"; echo "SHA-256: $("$MKHASH" sha256 "$OUTFILE")"
}
usage() { echo "Usage: $0 github REPO TAG NAME VERSION [options]" >&2; exit 1; }
MODE="${1:-}"
SOURCE_URL=""
case "$MODE" in
  github)
    [[ $# -ge 5 ]] || usage
    NAME="$4" VERSION="$5"
    SOURCE_URL="https://codeload.github.com/$2/tar.gz/$3"
    shift 5 ;;
  *) usage ;;
esac
options_parse "$@"
tools_prepare
cargo_prepare
source_fetch
SRCDIR="${WORK_DIR}/src/${TOP_DIR}"
archive_extract
cargo_vendor "$SRCDIR" "${CARGO_SUBDIR:+${CARGO_SUBDIR}/}Cargo.toml"
echo ">>> Creating vendor tarball: ${OUTFILE} ..."
make_tarball "$TOP_DIR" "$OUTFILE"
result_print
