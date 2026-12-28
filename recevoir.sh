# La machine d'essai fabrique une clé jetable, publie la moitié publique, attend le paquet chiffré pour elle, puis le vérifie.
set -e; N="$1"; ATTENDU="$2"; R="https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git"
mkdir -p ../boite; cd ../boite
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out prive.pem 2>/dev/null; openssl pkey -in prive.pem -pubout -out cle.pem
git init -q k; cp cle.pem k/; cd k; git checkout -q -b "cle-$N"; git add cle.pem
git -c user.name=essai -c user.email=essai@users.noreply.github.com commit -qm "cle jetable $N"; git push -qf "$R" "cle-$N"; cd ..
for i in $(seq 90); do git clone -q --depth 1 -b "paquet-$N" "$R" p 2>/dev/null && break; sleep 8; done
openssl pkeyutl -decrypt -inkey prive.pem -pkeyopt rsa_padding_mode:oaep -in p/k.bin -out k.txt
openssl enc -d -aes-256-ctr -pbkdf2 -pass file:k.txt -in p/charge.bin -out charge.tgz
python -c "import hashlib,sys;h=hashlib.sha256(open('charge.tgz','rb').read()).hexdigest();print('paquet',h);sys.exit(h!=sys.argv[1])" "$ATTENDU"
mkdir -p ../travail; tar xzf charge.tgz -C ../travail
