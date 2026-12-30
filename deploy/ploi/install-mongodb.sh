#!/usr/bin/env bash
# Installe MongoDB 8.0 sur le serveur, en ecoute locale et avec authentification.
# Usage : sudo bash install-mongodb.sh
# A lancer une seule fois, sur un serveur qui n'a pas deja MongoDB.
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "Lancer avec sudo."; exit 1; }
if command -v mongod >/dev/null; then echo "MongoDB est deja installe : arret, rien n'a ete modifie."; exit 1; fi
if [ "$(uname -m)" = x86_64 ] && ! grep -qw avx /proc/cpuinfo; then
  echo "Ce processeur n'a pas AVX, requis par MongoDB 5 et plus. Utiliser MongoDB Atlas."; exit 1
fi
. /etc/os-release
case "${VERSION_CODENAME:-}" in
  focal|jammy|noble) ;;
  *) echo "Ubuntu ${VERSION_CODENAME:-inconnu} n'est pas prevu par ce script. Rien n'a ete modifie."; exit 1 ;;
esac

apt-get update
apt-get install -y gnupg curl openssl
curl -fsSL https://pgp.mongodb.com/server-8.0.asc | gpg --dearmor --yes -o /usr/share/keyrings/mongodb-server-8.0.gpg
echo "deb [ arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-8.0.gpg ] https://repo.mongodb.org/apt/ubuntu ${VERSION_CODENAME}/mongodb-org/8.0 multiverse" \
  > /etc/apt/sources.list.d/mongodb-org-8.0.list
apt-get update
apt-get install -y mongodb-org
systemctl enable --now mongod

for _ in $(seq 30); do mongosh --quiet --eval 'db.runCommand({ping:1}).ok' >/dev/null 2>&1 && break; sleep 1; done

export NS_PASS ADMIN_PASS
NS_PASS=$(openssl rand -hex 24)
ADMIN_PASS=$(openssl rand -hex 24)
mongosh --quiet --eval '
  db.getSiblingDB("admin").createUser({user: "admin", pwd: process.env.ADMIN_PASS, roles: ["root"]});
' >/dev/null
mongosh --quiet -u admin -p "$ADMIN_PASS" --authenticationDatabase admin --eval '
  db.getSiblingDB("nightscout").createUser({user: "nightscout", pwd: process.env.NS_PASS, roles: [{role: "readWrite", db: "nightscout"}]});
' >/dev/null

# Active l'authentification (le paquet livre "#security:" en commentaire).
grep -q '^security:' /etc/mongod.conf || printf '\nsecurity:\n  authorization: enabled\n' >> /etc/mongod.conf
systemctl restart mongod

echo
echo "A conserver dans un gestionnaire de mots de passe :"
echo "  Administrateur MongoDB : admin / ${ADMIN_PASS}"
echo
echo "Ligne a mettre dans le .env de Ploi :"
echo "MONGODB_URI=\"mongodb://nightscout:${NS_PASS}@127.0.0.1:27017/nightscout?authSource=nightscout\""
