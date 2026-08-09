#!/bin/sh

set -eu
set -f

bootstrap_die() {
  printf 'cafops bootstrap: %s\n' "$1" >&2
  exit 1
}

bootstrap_require_command() {
  command -v "$1" >/dev/null 2>&1 || bootstrap_die "required command is missing: $1"
}

bootstrap_sha256() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{ print $1 }'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{ print $1 }'
  else
    bootstrap_die 'a SHA-256 verifier (shasum or sha256sum) is required'
  fi
}

bootstrap_sha256_stream() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 | awk '{ print $1 }'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum | awk '{ print $1 }'
  else
    bootstrap_die 'a SHA-256 verifier (shasum or sha256sum) is required'
  fi
}

bootstrap_verify_file() {
  bootstrap_verify_path=$1
  bootstrap_verify_size=$2
  bootstrap_verify_sha=$3
  [ -f "$bootstrap_verify_path" ] || bootstrap_die "verified input is missing: $(basename "$bootstrap_verify_path")"
  bootstrap_actual_size=$(wc -c < "$bootstrap_verify_path" | tr -d '[:space:]')
  [ "$bootstrap_actual_size" = "$bootstrap_verify_size" ] || bootstrap_die "size verification failed for $(basename "$bootstrap_verify_path")"
  bootstrap_actual_sha=$(bootstrap_sha256 "$bootstrap_verify_path")
  [ "$bootstrap_actual_sha" = "$bootstrap_verify_sha" ] || bootstrap_die "SHA-256 verification failed for $(basename "$bootstrap_verify_path")"
}

bootstrap_download() {
  bootstrap_download_url=$1
  bootstrap_download_target=$2
  case "$bootstrap_download_url" in
    https://*) ;;
    *) bootstrap_die 'bootstrap downloads require an explicit HTTPS URL' ;;
  esac
  curl --fail --location --proto '=https' --proto-redir '=https' --tlsv1.2 --output "$bootstrap_download_target" "$bootstrap_download_url"
}

bootstrap_script_directory=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
bootstrap_lock_path="$bootstrap_script_directory/bootstrap.lock"
bootstrap_bundle_path="$bootstrap_script_directory/cafops-bootstrap.mjs"
bootstrap_command=${1:-plan}

case "$bootstrap_command" in
  plan|apply|verify) ;;
  *) bootstrap_die 'usage: cafops-bootstrap.sh [plan|apply|verify]' ;;
esac

bootstrap_require_command awk
bootstrap_require_command basename
bootstrap_require_command dirname
bootstrap_require_command tr
bootstrap_require_command uname
bootstrap_require_command wc

[ -f "$bootstrap_lock_path" ] || bootstrap_die 'bootstrap.lock is missing'

awk -F '\t' '
  NR == 1 {
    if ($0 != "# gamecarry.cafops-bootstrap-lock@1") bad = 1
    next
  }
  /^#/ { next }
  $1 == "node-version" && NF == 2 {
    if ($2 !~ /^[0-9]+\.[0-9]+\.[0-9]+$/) bad = 1
    node_version += 1
    next
  }
  $1 == "release-key" && NF == 5 {
    if ($2 !~ /^https:\/\// || $3 !~ /^[1-9][0-9]*$/ || $4 !~ /^[0-9a-f]+$/ || length($4) != 64 || $5 !~ /^[0-9A-F]+$/ || length($5) != 40) bad = 1
    release_key += 1
    next
  }
  $1 == "signed-checksums" && NF == 5 {
    if ($2 !~ /^https:\/\// || $3 !~ /^[1-9][0-9]*$/ || $4 !~ /^[0-9a-f]+$/ || length($4) != 64 || $5 !~ /^[0-9A-F]+$/ || length($5) != 40) bad = 1
    signed_checksums += 1
    next
  }
  $1 == "bundle" && NF == 4 {
    if ($2 !~ /^[A-Za-z0-9._-]+$/ || $3 !~ /^[1-9][0-9]*$/ || $4 !~ /^[0-9a-f]+$/ || length($4) != 64) bad = 1
    bundle += 1
    next
  }
  $1 == "platform" && NF == 8 {
    key = $2 "/" $3
    if (($2 != "darwin" && $2 != "linux") || ($3 != "arm64" && $3 != "x64") || seen_platform[key] || $4 !~ /^https:\/\// || $5 !~ /^[1-9][0-9]*$/ || $6 !~ /^[0-9a-f]+$/ || length($6) != 64 || $7 !~ /^[A-Za-z0-9._-]+$/ || $8 !~ /^[0-9a-f]+$/ || length($8) != 64) bad = 1
    seen_platform[key] = 1
    platform += 1
    next
  }
  { bad = 1 }
  END {
    if (bad || node_version != 1 || release_key != 1 || signed_checksums != 1 || bundle != 1 || platform != 4) exit 1
  }
' "$bootstrap_lock_path" || bootstrap_die 'bootstrap.lock has an invalid or incomplete schema'

bootstrap_node_version=$(awk -F '\t' '$1 == "node-version" { print $2 }' "$bootstrap_lock_path")
bootstrap_release_key_record=$(awk -F '\t' '$1 == "release-key" { print $2 FS $3 FS $4 FS $5 }' "$bootstrap_lock_path")
bootstrap_signed_checksums_record=$(awk -F '\t' '$1 == "signed-checksums" { print $2 FS $3 FS $4 FS $5 }' "$bootstrap_lock_path")
bootstrap_bundle_record=$(awk -F '\t' '$1 == "bundle" { print $2 FS $3 FS $4 }' "$bootstrap_lock_path")

bootstrap_os_raw=$(uname -s)
case "$bootstrap_os_raw" in
  Darwin) bootstrap_platform=darwin ;;
  Linux) bootstrap_platform=linux ;;
  *) bootstrap_die "unsupported operating system: $bootstrap_os_raw" ;;
esac

bootstrap_arch_raw=$(uname -m)
case "$bootstrap_arch_raw" in
  arm64|aarch64) bootstrap_architecture=arm64 ;;
  x86_64|amd64) bootstrap_architecture=x64 ;;
  *) bootstrap_die "unsupported architecture: $bootstrap_arch_raw" ;;
esac

bootstrap_platform_record=$(awk -F '\t' -v platform="$bootstrap_platform" -v architecture="$bootstrap_architecture" '
  $1 == "platform" && $2 == platform && $3 == architecture { print $4 FS $5 FS $6 FS $7 FS $8; matches += 1 }
  END { if (matches != 1) exit 1 }
' "$bootstrap_lock_path") || bootstrap_die 'bootstrap.lock does not contain exactly one matching platform'

bootstrap_old_ifs=$IFS
IFS=$(printf '\t')
set -- $bootstrap_release_key_record
IFS=$bootstrap_old_ifs
[ "$#" -eq 4 ] || bootstrap_die 'release-key lock record is malformed'
bootstrap_release_key_url=$1
bootstrap_release_key_size=$2
bootstrap_release_key_sha=$3
bootstrap_signer_fingerprint=$4

IFS=$(printf '\t')
set -- $bootstrap_signed_checksums_record
IFS=$bootstrap_old_ifs
[ "$#" -eq 4 ] || bootstrap_die 'signed-checksums lock record is malformed'
bootstrap_signed_checksums_url=$1
bootstrap_signed_checksums_size=$2
bootstrap_signed_checksums_sha=$3
bootstrap_signed_checksums_signer=$4

IFS=$(printf '\t')
set -- $bootstrap_bundle_record
IFS=$bootstrap_old_ifs
[ "$#" -eq 3 ] || bootstrap_die 'bundle lock record is malformed'
bootstrap_bundle_name=$1
bootstrap_bundle_size=$2
bootstrap_bundle_sha=$3

IFS=$(printf '\t')
set -- $bootstrap_platform_record
IFS=$bootstrap_old_ifs
[ "$#" -eq 5 ] || bootstrap_die 'platform lock record is malformed'
bootstrap_node_url=$1
bootstrap_node_archive_size=$2
bootstrap_node_archive_sha=$3
bootstrap_node_top_directory=$4
bootstrap_node_executable_sha=$5

[ "$bootstrap_bundle_name" = 'cafops-bootstrap.mjs' ] || bootstrap_die 'the stage-zero bundle name is not recognized'
[ "$bootstrap_signed_checksums_signer" = "$bootstrap_signer_fingerprint" ] || bootstrap_die 'release key and signed checksums name different signers'
case "$bootstrap_node_version:$bootstrap_node_top_directory" in
  22.22.0:node-v22.22.0-*) ;;
  *) bootstrap_die 'Node version and archive root are inconsistent' ;;
esac

bootstrap_verify_file "$bootstrap_bundle_path" "$bootstrap_bundle_size" "$bootstrap_bundle_sha"

bootstrap_data_home=${XDG_DATA_HOME:-${HOME:-}/.local/share}
[ -n "$bootstrap_data_home" ] || bootstrap_die 'HOME or XDG_DATA_HOME is required for the default install root'
bootstrap_install_root=${CAFOPS_BOOTSTRAP_ROOT:-$bootstrap_data_home/cafops-bootstrap}
case "$bootstrap_install_root" in
  /*) ;;
  *) bootstrap_die 'bootstrap install root must be absolute' ;;
esac
case "$bootstrap_install_root" in
	/var/folders/*) ;;
  ''|/|/bin|/bin/*|/etc|/etc/*|/opt|/opt/*|/sbin|/sbin/*|/usr|/usr/*|/var|/var/*|/System|/System/*|/Library|/Library/*|"${HOME:-}")
    bootstrap_die 'refusing an unsafe bootstrap install root'
    ;;
esac
[ ! -L "$bootstrap_install_root" ] || bootstrap_die 'bootstrap install root must not be a symbolic link'

bootstrap_node_directory="$bootstrap_install_root/versions/node-v$bootstrap_node_version-$bootstrap_platform-$bootstrap_architecture"
bootstrap_bundle_directory="$bootstrap_install_root/versions/cafops-bootstrap-$bootstrap_bundle_sha"
bootstrap_release_id="node-$bootstrap_node_version-$bootstrap_platform-$bootstrap_architecture-bundle-$(printf '%s' "$bootstrap_bundle_sha" | cut -c 1-16)"
bootstrap_release_directory="$bootstrap_install_root/releases/$bootstrap_release_id"
bootstrap_current="$bootstrap_install_root/current"
bootstrap_receipts="$bootstrap_install_root/receipts"
bootstrap_node_source_marker="$bootstrap_node_directory/.cafops-source-sha256"

bootstrap_reject_managed_link() {
  [ ! -L "$1" ] || bootstrap_die "managed bootstrap path must not be a symbolic link: $2"
}

bootstrap_reject_managed_link "$bootstrap_install_root/cache" cache
bootstrap_reject_managed_link "$bootstrap_install_root/releases" releases
bootstrap_reject_managed_link "$bootstrap_install_root/versions" versions
bootstrap_reject_managed_link "$bootstrap_receipts" receipts
bootstrap_reject_managed_link "$bootstrap_node_directory" node-runtime
bootstrap_reject_managed_link "$bootstrap_bundle_directory" bootstrap-bundle
bootstrap_reject_managed_link "$bootstrap_release_directory" release

bootstrap_node_directory_is_valid() {
	[ -x "$bootstrap_node_directory/bin/node" ] || return 1
	[ -f "$bootstrap_node_source_marker" ] || return 1
	[ "$(wc -c < "$bootstrap_node_source_marker" | tr -d '[:space:]')" = 65 ] || return 1
	[ "$(tr -d '\n' < "$bootstrap_node_source_marker")" = "$bootstrap_node_archive_sha" ] || return 1
	[ "$(bootstrap_sha256 "$bootstrap_node_directory/bin/node")" = "$bootstrap_node_executable_sha" ] || return 1
	[ "$("$bootstrap_node_directory/bin/node" --version)" = "v$bootstrap_node_version" ] || return 1
}

bootstrap_bundle_directory_is_valid() {
	[ -f "$bootstrap_bundle_directory/cafops-bootstrap.mjs" ] || return 1
	[ "$(wc -c < "$bootstrap_bundle_directory/cafops-bootstrap.mjs" | tr -d '[:space:]')" = "$bootstrap_bundle_size" ] || return 1
	[ "$(bootstrap_sha256 "$bootstrap_bundle_directory/cafops-bootstrap.mjs")" = "$bootstrap_bundle_sha" ] || return 1
}

bootstrap_release_directory_is_valid() {
	bootstrap_node_directory_is_valid || return 1
	bootstrap_bundle_directory_is_valid || return 1
	[ -x "$bootstrap_release_directory/cafops" ] || return 1
	[ -L "$bootstrap_release_directory/node" ] || return 1
	[ -L "$bootstrap_release_directory/bundle" ] || return 1
	[ "$(readlink "$bootstrap_release_directory/node")" = "$bootstrap_node_directory" ] || return 1
	[ "$(readlink "$bootstrap_release_directory/bundle")" = "$bootstrap_bundle_directory" ] || return 1
	bootstrap_expected_launcher_sha=$(printf '#!/bin/sh\nexec "%s/bin/node" "%s/cafops-bootstrap.mjs" "$@"\n' \
	  "$bootstrap_node_directory" "$bootstrap_bundle_directory" | bootstrap_sha256_stream)
	[ "$(bootstrap_sha256 "$bootstrap_release_directory/cafops")" = "$bootstrap_expected_launcher_sha" ] || return 1
}

bootstrap_release_is_valid() {
	bootstrap_release_directory_is_valid || return 1
	[ -L "$bootstrap_current" ] || return 1
	[ "$(readlink "$bootstrap_current")" = "$bootstrap_release_directory" ] || return 1
}

bootstrap_emit_receipt() {
  bootstrap_receipt_status=$1
  CAFOPS_BOOTSTRAP_ARCHITECTURE="$bootstrap_architecture" \
    CAFOPS_BOOTSTRAP_BUNDLE_SHA256="$bootstrap_bundle_sha" \
    CAFOPS_BOOTSTRAP_NODE_ARCHIVE_SHA256="$bootstrap_node_archive_sha" \
    CAFOPS_BOOTSTRAP_NODE_EXECUTABLE_SHA256="$bootstrap_node_executable_sha" \
    CAFOPS_BOOTSTRAP_PLATFORM="$bootstrap_platform" \
    CAFOPS_BOOTSTRAP_RECEIPT_DIRECTORY="$bootstrap_receipts" \
    CAFOPS_BOOTSTRAP_SIGNED_CHECKSUMS_SHA256="$bootstrap_signed_checksums_sha" \
    CAFOPS_BOOTSTRAP_SIGNER_FINGERPRINT="$bootstrap_signer_fingerprint" \
    CAFOPS_BOOTSTRAP_STATUS="$bootstrap_receipt_status" \
    "$bootstrap_node_directory/bin/node" "$bootstrap_bundle_directory/cafops-bootstrap.mjs" dev setup
}

if [ "$bootstrap_command" = plan ]; then
  printf '%s\n' \
    'Cafops stage-zero plan (read-only)' \
    "platform: $bootstrap_platform/$bootstrap_architecture" \
    "node: $bootstrap_node_version" \
    "node archive: sha256:$bootstrap_node_archive_sha ($bootstrap_node_archive_size bytes)" \
    "node executable: sha256:$bootstrap_node_executable_sha" \
    "signed checksums: sha256:$bootstrap_signed_checksums_sha, signer $bootstrap_signer_fingerprint" \
    "bootstrap bundle: sha256:$bootstrap_bundle_sha ($bootstrap_bundle_size bytes)" \
    "install root: $bootstrap_install_root" \
    'effects on apply: verified downloads when absent; side-by-side files; one atomic current-link switch; append-only receipt'
  exit 0
fi

bootstrap_require_command readlink

if [ "$bootstrap_command" = verify ]; then
  bootstrap_release_is_valid || bootstrap_die 'the current bootstrap release is absent or does not match the lock'
  printf 'cafops bootstrap verified: node %s; bundle sha256:%s; platform %s/%s\n' \
    "$bootstrap_node_version" "$bootstrap_bundle_sha" "$bootstrap_platform" "$bootstrap_architecture"
  exit 0
fi

if bootstrap_release_is_valid; then
  bootstrap_emit_receipt already-converged
  exit 0
fi

bootstrap_require_command chmod
bootstrap_require_command cp
bootstrap_require_command cut
bootstrap_require_command ln
bootstrap_require_command mkdir
bootstrap_require_command mktemp
bootstrap_require_command mv

if [ -e "$bootstrap_node_directory" ] && ! bootstrap_node_directory_is_valid; then
	bootstrap_die 'the installed Node directory does not match its admitted archive'
fi
if [ -e "$bootstrap_bundle_directory" ] && ! bootstrap_bundle_directory_is_valid; then
	bootstrap_die 'the installed Cafops bootstrap bundle does not match the lock'
fi
if [ -e "$bootstrap_release_directory" ] && ! bootstrap_release_directory_is_valid; then
	bootstrap_die 'the selected Cafops bootstrap release is incomplete or invalid'
fi

mkdir -p "$bootstrap_install_root/cache" "$bootstrap_install_root/releases" "$bootstrap_install_root/versions" "$bootstrap_receipts"
chmod 700 "$bootstrap_install_root" "$bootstrap_install_root/cache" "$bootstrap_install_root/releases" "$bootstrap_install_root/versions" "$bootstrap_receipts"
bootstrap_work_directory=$(mktemp -d "$bootstrap_install_root/cache/attempt.XXXXXX")
chmod 700 "$bootstrap_work_directory"

if [ ! -e "$bootstrap_node_directory" ]; then
	bootstrap_require_command curl
	bootstrap_require_command gpg
	bootstrap_require_command grep
	bootstrap_require_command tar
	bootstrap_key_path="$bootstrap_work_directory/release-key.asc"
	bootstrap_signed_checksums_path="$bootstrap_work_directory/SHASUMS256.txt.asc"
	bootstrap_checksums_path="$bootstrap_work_directory/SHASUMS256.txt"
	bootstrap_gpg_status_path="$bootstrap_work_directory/gpg-status.txt"
	bootstrap_gpg_home="$bootstrap_work_directory/gnupg"
	bootstrap_node_archive_name=$(basename "$bootstrap_node_url")
	bootstrap_node_archive_path="$bootstrap_work_directory/$bootstrap_node_archive_name"

	bootstrap_download "$bootstrap_release_key_url" "$bootstrap_key_path"
	bootstrap_verify_file "$bootstrap_key_path" "$bootstrap_release_key_size" "$bootstrap_release_key_sha"
	mkdir "$bootstrap_gpg_home"
	chmod 700 "$bootstrap_gpg_home"
	gpg --batch --no-autostart --homedir "$bootstrap_gpg_home" --import "$bootstrap_key_path" >/dev/null 2>&1
	bootstrap_imported_fingerprint=$(gpg --batch --no-autostart --homedir "$bootstrap_gpg_home" --with-colons --fingerprint "$bootstrap_signer_fingerprint" | awk -F ':' '$1 == "fpr" { print $10; exit }')
	[ "$bootstrap_imported_fingerprint" = "$bootstrap_signer_fingerprint" ] || bootstrap_die 'the imported Node release key fingerprint does not match the lock'

	bootstrap_download "$bootstrap_signed_checksums_url" "$bootstrap_signed_checksums_path"
	bootstrap_verify_file "$bootstrap_signed_checksums_path" "$bootstrap_signed_checksums_size" "$bootstrap_signed_checksums_sha"
	gpg --batch --no-autostart --homedir "$bootstrap_gpg_home" --status-fd 3 --output "$bootstrap_checksums_path" --decrypt "$bootstrap_signed_checksums_path" 3>"$bootstrap_gpg_status_path" >/dev/null 2>&1
	grep -F "[GNUPG:] VALIDSIG $bootstrap_signer_fingerprint " "$bootstrap_gpg_status_path" >/dev/null || bootstrap_die 'Node signed-checksum signature did not match the pinned release signer'
	bootstrap_signed_node_sha=$(awk -v filename="$bootstrap_node_archive_name" '
	  $2 == filename { value = $1; matches += 1 }
	  END { if (matches != 1) exit 1; print value }
	' "$bootstrap_checksums_path") || bootstrap_die 'the signed checksum list does not contain exactly one selected Node archive'
	[ "$bootstrap_signed_node_sha" = "$bootstrap_node_archive_sha" ] || bootstrap_die 'the lock disagrees with the signed Node checksum list'

	bootstrap_download "$bootstrap_node_url" "$bootstrap_node_archive_path"
	bootstrap_verify_file "$bootstrap_node_archive_path" "$bootstrap_node_archive_size" "$bootstrap_node_archive_sha"

	bootstrap_archive_listing="$bootstrap_work_directory/archive-entries.txt"
	tar -tJf "$bootstrap_node_archive_path" > "$bootstrap_archive_listing"
	awk -v root="$bootstrap_node_top_directory" '
	  $0 == root || $0 == root "/" { next }
	  index($0, root "/") != 1 { bad = 1 }
	  $0 ~ /(^|\/)\.\.(\/|$)/ { bad = 1 }
	  $0 ~ /^\// { bad = 1 }
	  END { if (bad || NR == 0) exit 1 }
	' "$bootstrap_archive_listing" || bootstrap_die 'the signed Node archive contains an unsafe path'

	bootstrap_extract_root="$bootstrap_work_directory/extracted"
	mkdir "$bootstrap_extract_root"
	tar -xJf "$bootstrap_node_archive_path" -C "$bootstrap_extract_root"
	[ -x "$bootstrap_extract_root/$bootstrap_node_top_directory/bin/node" ] || bootstrap_die 'the Node archive did not contain the expected runtime'
	[ "$(bootstrap_sha256 "$bootstrap_extract_root/$bootstrap_node_top_directory/bin/node")" = "$bootstrap_node_executable_sha" ] || bootstrap_die 'the extracted Node executable did not match the lock'
	[ "$("$bootstrap_extract_root/$bootstrap_node_top_directory/bin/node" --version)" = "v$bootstrap_node_version" ] || bootstrap_die 'the extracted Node runtime reported the wrong version'
	printf '%s\n' "$bootstrap_node_archive_sha" > "$bootstrap_extract_root/$bootstrap_node_top_directory/.cafops-source-sha256"
	chmod 400 "$bootstrap_extract_root/$bootstrap_node_top_directory/.cafops-source-sha256"
	mv "$bootstrap_extract_root/$bootstrap_node_top_directory" "$bootstrap_node_directory"
fi
bootstrap_node_directory_is_valid || bootstrap_die 'the installed Node runtime failed source verification'

if [ ! -e "$bootstrap_bundle_directory" ]; then
  bootstrap_bundle_candidate="$bootstrap_work_directory/bundle"
  mkdir "$bootstrap_bundle_candidate"
  cp "$bootstrap_bundle_path" "$bootstrap_bundle_candidate/cafops-bootstrap.mjs"
  chmod 500 "$bootstrap_bundle_candidate/cafops-bootstrap.mjs"
  bootstrap_verify_file "$bootstrap_bundle_candidate/cafops-bootstrap.mjs" "$bootstrap_bundle_size" "$bootstrap_bundle_sha"
	mv "$bootstrap_bundle_candidate" "$bootstrap_bundle_directory"
fi
bootstrap_bundle_directory_is_valid || bootstrap_die 'the installed Cafops bootstrap bundle failed verification'

if [ ! -e "$bootstrap_release_directory" ]; then
  bootstrap_release_candidate="$bootstrap_work_directory/release"
  mkdir "$bootstrap_release_candidate"
  ln -s "$bootstrap_node_directory" "$bootstrap_release_candidate/node"
  ln -s "$bootstrap_bundle_directory" "$bootstrap_release_candidate/bundle"
  printf '#!/bin/sh\nexec "%s/bin/node" "%s/cafops-bootstrap.mjs" "$@"\n' \
    "$bootstrap_node_directory" "$bootstrap_bundle_directory" > "$bootstrap_release_candidate/cafops"
  chmod 500 "$bootstrap_release_candidate/cafops"
	mv "$bootstrap_release_candidate" "$bootstrap_release_directory"
fi
bootstrap_release_directory_is_valid || bootstrap_die 'the assembled Cafops bootstrap release failed verification'

if [ -e "$bootstrap_current" ] && [ ! -L "$bootstrap_current" ]; then
  bootstrap_die 'refusing to replace a non-symlink current bootstrap entry'
fi
bootstrap_current_candidate="$bootstrap_install_root/.current.$$.candidate"
ln -s "$bootstrap_release_directory" "$bootstrap_current_candidate"
case "$bootstrap_platform" in
	darwin) mv -f -h "$bootstrap_current_candidate" "$bootstrap_current" ;;
	linux) mv -f -T "$bootstrap_current_candidate" "$bootstrap_current" ;;
esac

bootstrap_release_is_valid || bootstrap_die 'the installed bootstrap release failed post-switch verification'
bootstrap_emit_receipt bootstrap-installed
