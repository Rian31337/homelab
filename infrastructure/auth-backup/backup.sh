#!/bin/sh
# Codzienny backup LLDAP + Authelii na NAS (szyfrowany AES-256, haslo BACKUP_PASSPHRASE).
#
# Zawartosc archiwum: spojne kopie baz (sqlite3 .backup + integrity_check) oraz pliki potrzebne do odtworzenia:
#   lldap/users.db, lldap/.env (LLDAP_KEY_SEED - bez niego hasla w bazie sa bezuzyteczne), lldap/lldap_config.toml
#   authelia/db.sqlite3 (TOTP/passkeye/zgody), authelia/.env (klucz szyfrowania bazy), authelia/configuration.yml, authelia/oidc.pem
# Odtworzenie: openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -in auth-*.tar.gz.enc -pass env:BACKUP_PASSPHRASE | tar xz
set -eu
DST="${DST:-/backup}"
KEEP="${KEEP:-30}"
BACKUP_HOUR="${BACKUP_HOUR:-3}"

log() { echo "$(date '+%F %T') $*"; }

snap() { # $1 zrodlo, $2 cel
    sqlite3 "$1" ".backup '$2'"
    c="$(sqlite3 "$2" 'PRAGMA integrity_check;')"
    [ "$c" = "ok" ] || { log "ERROR: integrity_check $1: $c"; return 1; }
}

backup() {
    ts="$(date +%Y%m%d-%H%M%S)"
    w="$(mktemp -d)"
    mkdir -p "$w/lldap" "$w/authelia"
    snap /lldap/data/users.db "$w/lldap/users.db"
    snap /authelia/config/db.sqlite3 "$w/authelia/db.sqlite3"
    cp /lldap/.env "$w/lldap/.env"
    cp /lldap/data/lldap_config.toml "$w/lldap/" 2>/dev/null || true
    cp /authelia/.env /authelia/config/configuration.yml /authelia/secrets/oidc.pem "$w/authelia/"
    out="$DST/auth-${ts}.tar.gz.enc"
    tar -C "$w" -czf - . | openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -pass env:BACKUP_PASSPHRASE -out "${out}.part"
    mv "${out}.part" "$out"
    rm -rf "$w"
    # kontrola: archiwum da sie odszyfrowac i rozpakowac
    openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -in "$out" -pass env:BACKUP_PASSPHRASE | tar -tzf - >/dev/null
    ls -1 "$DST"/auth-*.tar.gz.enc 2>/dev/null | sort -r | tail -n +"$((KEEP + 1))" | while read -r old; do rm -f "$old"; done
    date '+%F %T %z' > "$DST/last_success"
    log "OK: $(basename "$out") ($(wc -c < "$out") B), kept $(ls -1 "$DST"/auth-*.tar.gz.enc | wc -l)"
}

seconds_until_next_run() {
    now="$(date +%s)"
    target="$(date -d "$(date +%Y-%m-%d) $(printf '%02d' "$BACKUP_HOUR"):00:00" +%s)"
    [ "$target" -gt "$now" ] || target=$((target + 86400))
    echo $((target - now))
}

[ -n "${BACKUP_PASSPHRASE:-}" ] || { log "ERROR: brak BACKUP_PASSPHRASE"; exit 1; }
backup || log "ERROR: backup failed"
while true; do
    s="$(seconds_until_next_run)"; log "next backup in ${s}s"; sleep "$s"
    backup || log "ERROR: backup failed"
done
