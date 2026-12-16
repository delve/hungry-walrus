#!/usr/bin/env bash
#
# Migrate Hungry Walrus data from one Android phone to another over ADB.
#
# Copies the Room database (nutrition plans, log history, recipes, recipe
# ingredients, food cache). Uses `run-as`, so the app must be a DEBUGGABLE
# build (the debug APK from `make build_debug_APK`) on BOTH phones.
# `adb backup` cannot be used because the manifest sets allowBackup="false".
#
# The USDA API key is NOT copied. It lives in EncryptedSharedPreferences,
# encrypted with a hardware-backed Android Keystore key that cannot leave the
# old phone. A copied prefs file is undecryptable on the new phone. Re-enter
# the key in Settings after migrating.
#
# Usage:
#   scripts/migrate_phone.sh devices                       # list connected serials
#   scripts/migrate_phone.sh backup  <old-serial> [dir]    # old phone -> local dir
#   scripts/migrate_phone.sh restore <new-serial> <dir>    # local dir -> new phone
#   scripts/migrate_phone.sh migrate <old-serial> <new-serial>  # both at once
#
# backup/restore let you migrate with only one phone plugged in at a time.

set -euo pipefail

PKG="com.delve.hungrywalrus"
DB="hungry_walrus.db"
DB_FILES=("$DB" "$DB-wal" "$DB-shm")
TMP_ON_DEVICE="/data/local/tmp/hw_migrate"

die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }

usage() { sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

command -v adb >/dev/null || die "adb not found on PATH"

check_device() {
    local s="$1"
    local state
    state=$(adb -s "$s" get-state 2>/dev/null) || die "device '$s' not found (see: $0 devices)"
    [[ "$state" == "device" ]] || die "device '$s' is in state '$state' (unlocked + USB debugging authorised?)"
    adb -s "$s" shell pm path "$PKG" >/dev/null 2>&1 \
        || die "$PKG is not installed on '$s'"
    adb -s "$s" shell run-as "$PKG" true >/dev/null 2>&1 \
        || die "run-as failed on '$s': the installed $PKG build is not debuggable. Install the debug APK."
}

# Does <path> (relative to the app's data dir) exist on device <serial>?
# Runs `test` inside `sh -c`: on some devices run-as cannot exec `test`
# directly ("exec failed for test: Permission denied") because it is only
# a shell builtin there.
has_file() {
    adb -s "$1" shell run-as "$PKG" sh -c "'test -f $2'" >/dev/null 2>&1
}

app_version() {
    adb -s "$1" shell dumpsys package "$PKG" | grep -m1 -o 'versionCode=[0-9]*' | cut -d= -f2
}

do_backup() {
    local src="$1" dir="$2"
    check_device "$src"
    mkdir -p "$dir"

    info "Stopping app on $src so the database is quiescent"
    adb -s "$src" shell am force-stop "$PKG"

    has_file "$src" "databases/$DB" \
        || die "no database found on $src (has the app been used?)"

    for f in "${DB_FILES[@]}"; do
        if has_file "$src" "databases/$f"; then
            info "Pulling $f"
            adb -s "$src" exec-out run-as "$PKG" cat "databases/$f" > "$dir/$f"
        else
            rm -f "$dir/$f"
        fi
    done

    app_version "$src" > "$dir/versionCode"

    # Fold any WAL contents into the main file so restore only needs one file.
    if command -v sqlite3 >/dev/null; then
        info "Checkpointing WAL and verifying integrity"
        sqlite3 "$dir/$DB" "PRAGMA wal_checkpoint(TRUNCATE);" >/dev/null
        rm -f "$dir/$DB-wal" "$dir/$DB-shm"
        local ok
        ok=$(sqlite3 "$dir/$DB" "PRAGMA integrity_check;")
        [[ "$ok" == "ok" ]] || die "integrity check failed: $ok"
        summarise "$dir/$DB"
    else
        info "sqlite3 not installed on host; keeping -wal/-shm alongside the DB"
    fi

    info "Backup complete: $dir"
}

summarise() {
    echo "    Row counts:"
    for t in $(sqlite3 "$1" "SELECT name FROM sqlite_master WHERE type='table'
                             AND name NOT LIKE 'sqlite_%' AND name NOT IN
                             ('android_metadata','room_master_table') ORDER BY name;"); do
        printf '      %-24s %s\n' "$t" "$(sqlite3 "$1" "SELECT COUNT(*) FROM \"$t\";")"
    done
}

do_restore() {
    local dst="$1" dir="$2"
    [[ -f "$dir/$DB" ]] || die "no $DB in '$dir'"
    check_device "$dst"

    if [[ -f "$dir/versionCode" ]]; then
        local want have
        want=$(cat "$dir/versionCode"); have=$(app_version "$dst")
        if [[ "$want" != "$have" ]]; then
            echo "WARNING: source app versionCode=$want, target versionCode=$have."
            echo "         Install the same APK on both phones to avoid Room schema mismatches."
            read -r -p "Continue anyway? [y/N] " ans
            [[ "$ans" =~ ^[Yy]$ ]] || exit 1
        fi
    fi

    if has_file "$dst" "databases/$DB"; then
        echo "WARNING: $dst already has Hungry Walrus data. It will be REPLACED."
        read -r -p "Continue? [y/N] " ans
        [[ "$ans" =~ ^[Yy]$ ]] || exit 1
        local keep="$dir/target-previous-$(date +%Y%m%d-%H%M%S)"
        mkdir -p "$keep"
        info "Saving the target's existing DB to $keep"
        for f in "${DB_FILES[@]}"; do
            has_file "$dst" "databases/$f" \
                && adb -s "$dst" exec-out run-as "$PKG" cat "databases/$f" > "$keep/$f"
        done
    fi

    info "Stopping app on $dst"
    adb -s "$dst" shell am force-stop "$PKG"

    adb -s "$dst" shell "rm -rf $TMP_ON_DEVICE && mkdir -p $TMP_ON_DEVICE && chmod 755 $TMP_ON_DEVICE"
    adb -s "$dst" shell run-as "$PKG" mkdir -p databases
    # Remove stale journal files so they cannot be replayed over the new DB.
    adb -s "$dst" shell run-as "$PKG" rm -f "databases/$DB-wal" "databases/$DB-shm" "databases/$DB-journal"

    for f in "${DB_FILES[@]}"; do
        [[ -f "$dir/$f" ]] || continue
        info "Pushing $f"
        adb -s "$dst" push "$dir/$f" "$TMP_ON_DEVICE/$f" >/dev/null
        adb -s "$dst" shell chmod 644 "$TMP_ON_DEVICE/$f"
        adb -s "$dst" shell run-as "$PKG" sh -c "'cat $TMP_ON_DEVICE/$f > databases/$f'"
    done
    adb -s "$dst" shell rm -rf "$TMP_ON_DEVICE"

    # Verify the bytes landed intact.
    local local_sum remote_sum
    local_sum=$(sha256sum "$dir/$DB" | cut -d' ' -f1)
    remote_sum=$(adb -s "$dst" exec-out run-as "$PKG" cat "databases/$DB" | sha256sum | cut -d' ' -f1)
    [[ "$local_sum" == "$remote_sum" ]] || die "checksum mismatch after restore"

    info "Restore complete and verified on $dst"
    cat <<EOF

Next steps on the new phone:
  1. Open Hungry Walrus and check your plan, log history and recipes.
  2. Settings -> re-enter your USDA API key (it cannot be migrated; see the header of this script).
EOF
}

cmd="${1:-}"; shift || true
case "$cmd" in
    devices) adb devices -l ;;
    backup)
        [[ $# -ge 1 ]] || usage 1
        do_backup "$1" "${2:-hungry-walrus-backup-$(date +%Y%m%d-%H%M%S)}" ;;
    restore)
        [[ $# -eq 2 ]] || usage 1
        do_restore "$1" "$2" ;;
    migrate)
        [[ $# -eq 2 ]] || usage 1
        [[ "$1" != "$2" ]] || die "source and target serials are the same"
        dir="hungry-walrus-backup-$(date +%Y%m%d-%H%M%S)"
        do_backup "$1" "$dir"
        do_restore "$2" "$dir" ;;
    -h|--help|help|"") usage 0 ;;
    *) usage 1 ;;
esac
