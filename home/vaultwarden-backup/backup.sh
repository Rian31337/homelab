#!/bin/sh
# Codzienny backup Vaultwardena na NAS (szyfrowany AES-256, haslo BACKUP_PASSPHRASE).
#
# Zawartosc archiwum (/data Vaultwardena): spojna kopia db.sqlite3 (sqlite3 .backup + integrity_check),
# rsa_key*.pem (podpis tokenow), config.json (ustawienia z panelu admina, jesli jest),
# attachments/ i sends/ (zalaczniki - zaszyfrowane po stronie klienta). icon_cache pomijany.
# Odtworzenie: openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -in vaultwarden-*.tar.gz.enc -pass env:BACKUP_PASSPHRASE | tar xz
set -eu
SRC="${SRC:-/source}"
DST="${DST:-/backup}"
KEEP="${KEEP:-30}"
BACKUP_HOUR="${BACKUP_HOUR:-3}"

log() { echo "$(date '+%F %T') $*"; }

backup() {
    ts="$(date +%Y%m%d-%H%M%S)"
    w="$(mktemp -d)"
    sqlite3 "$SRC/db.sqlite3" ".backup '$w/db.sqlite3'"
    c="$(sqlite3 "$w/db.sqlite3" 'PRAGMA integrity_check;')"
    [ "$c" = "ok" ] || { log "ERROR: integrity_check: $c"; rm -rf "$w"; return 1; }
    for f in "$SRC"/rsa_key* "$SRC/config.json"; do
        [ -f "$f" ] && cp "$f" "$w/"
    done
    for d in attachments sends; do
        [ -d "$SRC/$d" ] && cp -r "$SRC/$d" "$w/"
    done
    out="$DST/vaultwarden-${ts}.tar.gz.enc"
    tar -C "$w" -czf - . | openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -pass env:BACKUP_PASSPHRASE -out "${out}.part"
    mv "${out}.part" "$out"
    rm -rf "$w"
    # kontrola: archiwum da sie odszyfrowac i rozpakowac
    openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -in "$out" -pass env:BACKUP_PASSPHRASE | tar -tzf - >/dev/null
    ls -1 "$DST"/vaultwarden-*.tar.gz.enc 2>/dev/null | sort -r | tail -n +"$((KEEP + 1))" | while read -r old; do rm -f "$old"; done
    date '+%F %T %z' > "$DST/last_success"
    log "OK: $(basename "$out") ($(wc -c < "$out") B), kept $(ls -1 "$DST"/vaultwarden-*.tar.gz.enc | wc -l)"
}

seconds_until_next_run() {
    now="$(date +%s)"
    target="$(date -d "$(date +%Y-%m-%d) $(printf '%02d' "$BACKUP_HOUR"):00:00" +%s)"
    [ "$target" -gt "$now" ] || target=$((target + 86400))
    echo $((target - now))
}

[ -n "${BACKUP_PASSPHRASE:-}" ] || { log "ERROR: brak BACKUP_PASSPHRASE"; exit 1; }
[ -f "$SRC/db.sqlite3" ] || { log "ERROR: brak $SRC/db.sqlite3"; exit 1; }
backup || log "ERROR: backup failed"
while true; do
    s="$(seconds_until_next_run)"; log "next backup in ${s}s"; sleep "$s"
    backup || log "ERROR: backup failed"
done
