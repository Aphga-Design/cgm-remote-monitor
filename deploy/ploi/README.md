# Déployer Nightscout avec Ploi — nightscout.aphgadesign.com

Architecture : nginx (HTTPS, géré par Ploi) → Node sur `127.0.0.1:1337` → MongoDB sur `127.0.0.1:27017`.

Prérequis : Node 20, 22 ou 24, et au moins 2 Go de RAM (ou du swap) : la compilation utilise environ 1,2 Go.

## 1. DNS
Créer un enregistrement `A` : `nightscout` → IP du serveur Ploi.

## 2. Site
Dans Ploi, créer le site `nightscout.aphgadesign.com` : type **NodeJS**, web directory `/`, project directory `/`.
Installer ensuite le dépôt `Aphga-Design/cgm-remote-monitor`, branche `master`.

## 3. MongoDB
Ploi ne gère pas MongoDB. En SSH, une seule fois :

    sudo bash /home/ploi/nightscout.aphgadesign.com/deploy/ploi/install-mongodb.sh

Le script affiche la ligne `MONGODB_URI` à copier à l'étape 4. Ne pas ouvrir le port 27017 dans le pare-feu.
Autre choix : MongoDB Atlas; sauter le script et utiliser la chaîne de connexion d'Atlas.

## 4. Environnement
Copier `env.example` dans **Edit environment**, puis remplacer `MONGODB_URI` et `API_SECRET` (`openssl rand -hex 24`).
Vérifier aussi `DISPLAY_UNITS` (`mmol` ou `mg/dl`) et `ENABLE` (plugins et source des données).

## 5. Certificat
Demander le certificat Let's Encrypt **avant** de démarrer Node.

## 6. Déploiement
Coller `deploy.sh` dans **Deploy script**, puis lancer **Deploy now**.

## 7. Processus Node
Onglet **NodeJS** du site :

| Champ | Valeur |
| --- | --- |
| Service | Supervisor (redémarre seul après un reboot, contrairement à PM2) |
| Host | `127.0.0.1` |
| Port | `1337` |
| Start command | `node --env-file=.env lib/server/server.js` |
| Restart after deployment | activé |

`--env-file` est nécessaire : Nightscout ne lit pas le fichier `.env` de lui-même.

## 8. nginx
Dans la configuration NGINX du site, remplacer le bloc `location / { ... }` par `nginx-location.conf`.

## 9. Vérifier
    curl -I https://nightscout.aphgadesign.com/                      # 200
    curl -I https://nightscout.aphgadesign.com/api/v1/entries.json   # 401 : les données sont protégées
    curl -I https://nightscout.aphgadesign.com/.env                  # 403 ou 404, jamais 200

Ouvrir le site, s'authentifier avec `API_SECRET`, puis créer dans `/admin` un jeton `readable` par personne qui consulte.

## Dépannage
| Symptôme | Cause probable |
| --- | --- |
| Redirection en boucle | `X-Forwarded-Proto` absent du bloc nginx |
| 502 | Node arrêté, ou port différent entre `.env`, l'onglet NodeJS et nginx |
| « MongoDB connection string is missing » | `--env-file=.env` absent de la commande de démarrage |
| Changement au `.env` sans effet | Redémarrer le processus dans l'onglet NodeJS |
| Compilation « Killed » | Mémoire insuffisante : ajouter du swap |

## Sauvegardes
Les sauvegardes de bases de données de Ploi ne couvrent pas MongoDB. `backup-mongodb.sh` garde 14 jours de
sauvegardes dans `/home/ploi/backups/nightscout`. Tâche cron, utilisateur `ploi`, `15 3 * * *` :

    bash /home/ploi/nightscout.aphgadesign.com/deploy/ploi/backup-mongodb.sh > /home/ploi/backup-nightscout.log 2>&1

Ces fichiers sont sur le même serveur que la base : en garder aussi une copie ailleurs.

Restaurer (remplace le contenu actuel des collections; arrêter Nightscout avant) :

    cd /home/ploi/nightscout.aphgadesign.com
    mongorestore --uri="$(node --env-file=.env -p process.env.MONGODB_URI)" --drop --gzip --archive=FICHIER.archive.gz
