#!/bin/sh
# Daily consistent backup of the 2FAuth SQLite DB to the NAS.
#
# - Takes the snapshot with `sqlite3 .backup` (safe while 2FAuth is running),
#   verifies it with PRAGMA integrity_check, gzips it and writes it atomically.
# - Runs once at container start, then every day at BACKUP_HOUR (TZ local time).
# - Keeps the newest KEEP backups; writes last_success (timestamp) for monitoring.
#
# Restoring also needs APP_KEY from home/2fauth/docker-compose.yaml - the
# secrets inside the DB are encrypted with it.
set -eu

SRC="${SRC:-/source/database.sqlite}"
DST="${DST:-/backup}"
KEEP="${KEEP:-30}"
BACKUP_HOUR="${BACKUP_HOUR:-3}"

log() { echo "$(date '+%F %T') $*"; }

backup() {
    ts="$(date +%Y%m%d-%H%M%S)"
    tmp="/tmp/2fauth-${ts}.sqlite"
    out="${DST}/2fauth-${ts}.sqlite.gz"

    sqlite3 "$SRC" ".backup '${tmp}'"
    check="$(sqlite3 "$tmp" 'PRAGMA integrity_check;')"
    if [ "$check" != "ok" ]; then
        log "ERROR: integrity_check failed: ${check}"
        rm -f "$tmp"
        return 1
    fi

    gzip -c "$tmp" > "${out}.part"
    mv "${out}.part" "$out"
    rm -f "$tmp"

    # Rotation: keep only the newest $KEEP backups.
    ls -1 "$DST"/2fauth-*.sqlite.gz 2>/dev/null | sort -r | tail -n +"$((KEEP + 1))" | while read -r old; do
        rm -f "$old"
    done

    date '+%F %T %z' > "${DST}/last_success"
    log "OK: $(basename "$out") ($(wc -c < "$out") B), kept $(ls -1 "$DST"/2fauth-*.sqlite.gz | wc -l)"
}

seconds_until_next_run() {
    now="$(date +%s)"
    target="$(date -d "$(date +%Y-%m-%d) $(printf '%02d' "$BACKUP_HOUR"):00:00" +%s)"
    [ "$target" -gt "$now" ] || target=$((target + 86400))
    echo $((target - now))
}

[ -f "$SRC" ] || { log "ERROR: ${SRC} not found"; exit 1; }

backup || log "ERROR: backup failed"
while true; do
    wait_s="$(seconds_until_next_run)"
    log "next backup in ${wait_s}s"
    sleep "$wait_s"
    backup || log "ERROR: backup failed"
done
