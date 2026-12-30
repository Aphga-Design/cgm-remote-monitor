# A coller dans Ploi : Site > Deploy script
set -e
cd /home/ploi/nightscout.aphgadesign.com
git pull origin master

# npm ci installe les dependances ET compile l'interface (postinstall webpack).
# La limite de memoire evite que webpack monte a pres de 2 Go.
NODE_OPTIONS="--max-old-space-size=768" npm ci --no-audit --no-fund

echo "Nightscout deploye"
