#!/usr/bin/env bash
# Workstation entry point; never called by database/container initialization.
set -euo pipefail
umask 077
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
fail() { printf 'UTT migrations: %s\n' "$*" >&2; exit 1; }
usage() { printf '%s\n' 'Usage: bash dbmate.sh {migrate|status|rollback|new NAME|--version|--help}' 'Connection: migrations/.env; missing local file falls back to root .env with a warning.'; }
command_name=${1:---help}
shift "$(( $# > 0 ? 1 : 0 ))"
case "$command_name" in
    --help) usage; exit 0 ;;
    --version) (( $# == 0 )) || fail 'Unexpected arguments.' ;;
    new) (( $# == 1 )) && [[ $1 =~ ^[a-z][a-z0-9_-]*$ ]] || fail 'Use new followed by a lowercase migration name.' ;;
    migrate|rollback) for arg in "$@"; do [[ $arg == --verbose ]] || fail "Unsupported argument: $arg"; done ;;
    status) for arg in "$@"; do [[ $arg == --exit-code || $arg == --quiet ]] || fail "Unsupported argument: $arg"; done ;;
    *) usage >&2; fail "Unsupported command: $command_name" ;;
esac
env_file="$root/.env"
if [[ ! -f $env_file ]]; then
    if [[ -f $root/../../.env ]]; then
        env_file="$root/../../.env"
        printf 'UTT migrations WARNING: migrations/.env is missing; using repository-root .env (%s).\n' "$env_file" >&2
    else
        case "$command_name" in
            migrate|status|rollback) fail 'No connection file. Copy migrations/.env.example to migrations/.env and configure it.' ;;
        esac
    fi
fi
version=$(tr -d '\r\n' < "$root/dbmate.version")
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail 'Invalid dbmate.version.'
case "$(uname -s)" in Linux) platform=linux ;; Darwin) platform=macos ;; *) fail 'Use dbmate.cmd on Windows.' ;; esac
case "$(uname -m)" in x86_64|amd64) arch=amd64 ;; arm64|aarch64) arch=arm64 ;; i386|i686) arch=386 ;; armv7l) arch=arm ;; *) fail 'Unsupported processor architecture.' ;; esac
asset="dbmate-$platform-$arch"
expected=$(awk -v asset="$asset" '$2 == asset { print $1 }' "$root/checksums.sha256")
[[ $expected =~ ^[a-f0-9]{64}$ ]] || fail "No pinned checksum for $asset."
cache="$root/.bin/$version/$platform/$arch"
mkdir -p -- "$cache"
binary="$cache/$asset"
digest() {
    if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}';
    elif command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{print $1}';
    else fail 'Install sha256sum or shasum.'; fi
}
if [[ ! -f $binary ]]; then
    download=$(mktemp "$cache/download.XXXXXXXX")
    trap 'rm -f -- "$download"' EXIT
    curl --fail --location --proto '=https' --tlsv1.2 --retry 3 \
        "https://github.com/amacneil/dbmate/releases/download/v$version/$asset" -o "$download"
    [[ $(digest "$download") == "$expected" ]] || fail 'Downloaded binary checksum mismatch.'
    chmod 700 "$download"
    mv -f -- "$download" "$binary"
    trap - EXIT
fi
[[ $(digest "$binary") == "$expected" ]] || fail "Cached binary checksum mismatch; remove $binary and retry."
identifiers=()
for file in "$root/sql/"*.sql; do
    [[ -e $file ]] || continue
    name=${file##*/}
    [[ $name =~ ^[0-9]{14}_[a-z0-9][a-z0-9_-]*\.sql$ ]] || fail "Invalid migration filename: $name"
    identifiers+=("${name:0:14}")
done
if (( ${#identifiers[@]} > 0 )); then
    [[ -z $(printf '%s\n' "${identifiers[@]}" | sort | uniq -d) ]] || fail 'Duplicate migration timestamps.'
fi
# Use dbmate's native dotenv reader, never source/evaluate the file as shell code.
options=(--env-file "$env_file" --driver postgres --env DATABASE_URL
    --migrations-dir "$root/sql" --migrations-table utt_pkg.schema_migrations
    --no-dump-schema --migration-lock --migration-lock-timeout 30s)
# migrate --strict checks ordering; status --strict also detects missing applied files.
if [[ $command_name == migrate ]]; then
    "$binary" "${options[@]}" status --strict >/dev/null
fi
case "$command_name" in migrate|status|rollback) options+=("$command_name" --strict) ;; *) options+=("$command_name") ;; esac
exec "$binary" "${options[@]}" "$@"
