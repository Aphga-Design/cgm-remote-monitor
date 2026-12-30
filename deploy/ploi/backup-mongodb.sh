#!/usr/bin/env bash
# Sauvegarde la base MongoDB de Nightscout (a lancer avec l'utilisateur ploi, sans sudo).
# Usage : bash backup-mongodb.sh
# Restauration : voir README.md
set -euo pipefail
umask 077

SITE_DIR="${SITE_DIR:-/home/ploi/nightscout.aphgadesign.com}"
BACKUP_DIR="${BACKUP_DIR:-$HOME/backups/nightscout}"
KEEP_DAYS="${KEEP_DAYS:-14}"

mkdir -p "$BACKUP_DIR"
CONF=$(mktemp)
FILE="$BACKUP_DIR/nightscout-$(date +%Y-%m-%d-%H%M%S).archive.gz"
trap 'rm -f "$CONF" "$FILE.tmp"' EXIT
trap 'echo "ECHEC de la sauvegarde"' ERR

# L'URI passe par un fichier prive : le mot de passe n'apparait pas dans la liste des processus.
node --env-file="$SITE_DIR/.env" -p '"uri: " + JSON.stringify(process.env.MONGODB_URI)' > "$CONF"

mongodump --config="$CONF" --gzip --archive="$FILE.tmp"
[ -s "$FILE.tmp" ]
mv "$FILE.tmp" "$FILE"

# Le menage n'a lieu qu'apres une sauvegarde reussie.
find "$BACKUP_DIR" -name 'nightscout-*.archive.gz' -mtime +"$KEEP_DAYS" -delete

echo "Sauvegarde OK : $FILE ($(du -h "$FILE" | cut -f1))"
