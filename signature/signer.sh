#!/usr/bin/env bash
# Signature GodGift Core, étape 2 (Linux). Attend le code SimplySign posté par le PROPRIÉTAIRE du dépôt, signe CE fichier seul.
set -euo pipefail
[[ "$V" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ && "$HE" =~ ^[0-9a-f]{64}$ ]] || { echo "entrées invalides"; exit 1; }
echo "$HE  in/GodGift_Core_v$V.exe" | sha256sum -c
[ -n "${CERTUM_EMAIL:-}" ] || { echo "secret CERTUM_EMAIL absent"; exit 1; }
mkdir -m 700 -p "$XDG_RUNTIME_DIR" out
cargo install --locked ssign --version =0.1.13 --root "$RUNNER_TEMP/s"
N=$(gh issue create -R "$GITHUB_REPOSITORY" -t "Signature v$V : envoie ton code SimplySign" \
  -b "Exe à signer : $HE (refabriqué ici, identique à l'exe testé, et commence bien par l'empreinte que tu as saisie). Réponds avec les 6 chiffres de SimplySign, rien d'autre. Lu, utilisé et effacé aussitôt. 5 min au plus." | grep -o '[0-9]*$')
echo "n=$N" >> "$GITHUB_OUTPUT"
for i in $(seq 150); do
  J=$(gh api "repos/$GITHUB_REPOSITORY/issues/$N/comments" --jq '[.[]|select(.author_association=="OWNER")|{id,body}]|last' || true)
  if [ -n "$J" ] && [ "$J" != null ]; then
    gh api -X DELETE "repos/$GITHUB_REPOSITORY/issues/comments/$(jq -r .id <<<"$J")" >/dev/null || true
    C=$(jq -r .body <<<"$J" | tr -d '[:space:]')
    if [[ "$C" =~ ^[0-9]{6}$ ]]; then
      echo "::add-mask::$C"
      rm -rf sortie; mkdir sortie  # v5 (E108) : -o de ssign est un DOSSIER ; on y prend l'exe signé, où qu'il soit, et il doit être seul
      if CERTUM_TOKEN="$C" "$RUNNER_TEMP/s/bin/ssign" -o sortie "in/GodGift_Core_v$V.exe"; then
        mapfile -t F < <(find sortie -type f -name '*.exe')
        [ "${#F[@]}" = 1 ] || { echo "ssign a rendu ${#F[@]} exe au lieu d'un : arrêt"; exit 1; }
        [ "$(sha256sum "${F[0]}" | cut -d' ' -f1)" != "$HE" ] || { echo "l'exe rendu n'est pas signé : arrêt"; exit 1; }
        mv "${F[0]}" "out/GodGift_Core_v$V.exe"; echo "signé"; exit 0
      fi
      echo "signature refusée (code expiré ?) : envoie un nouveau code"
    fi
  fi
  sleep 2
done
echo "aucun code reçu : rien n'est signé"; exit 1
