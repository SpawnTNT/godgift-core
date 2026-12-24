# Gestes d'Arthur

Connecté à GitHub. Rien de secret sur cette page.

## A. Passer citadelle-2 en v0.2.31

Le premier échange du réseau est réussi : Mac et citadelle-2, le 24/12 à 19:07.

**[Ouvrir le bouton](https://github.com/SpawnTNT/serveur/actions/workflows/poser.yml)** : *Run workflow*, serveur **citadelle-2**, coller, *Run workflow*.

```
6e85d2c0778c10c85bc7d860d560f9699de1fa8a64f8d102926913b373f8d536
```

Prend la v0.2.31 sur le site, vérifie son empreinte et garde l'identité, les clés et le registre. Si elle ne démarre pas, l'ancienne version revient seule. [Lire le script](https://github.com/SpawnTNT/godgift-core/blob/main/serveur/CITADELLE_2_V0231_2026-12-24.sh).

## B. Signer la v0.2.31 pour Windows

Circuit rejoué en entier le 24/12 avec ce dossier, sans vraie signature : VERT.

### 1. Ajouter le signeur v5 (une seule fois)

**[Ajouter le signeur v5](https://github.com/SpawnTNT/signature/new/main?filename=.github/workflows/signer_v5.yml&value=%23%20Signeur%20GodGift%20Core%20v5%20%2824%2F12%29%20%3A%20corrige%20E108%20et%20E109.%2064%20caract%C3%A8res%20exig%C3%A9s%2C%20donc%20%C3%A9galit%C3%A9%20compl%C3%A8te.%20Scripts%20fig%C3%A9s%20au%20commit%207c5ad99456abb56c85e59c2f44ae854231a56bcc%20de%20SpawnTNT%2Fgodgift-core%2C%20v%C3%A9rifi%C3%A9s%20par%20empreinte.%0Aname%3A%20signer%20v5%0Aon%3A%0A%20%20workflow_dispatch%3A%0A%20%20%20%20inputs%3A%0A%20%20%20%20%20%20version%3A%20%7Bdescription%3A%20%22version%2C%20ex.%200.2.18%22%2C%20required%3A%20true%7D%0A%20%20%20%20%20%20empreinte%3A%20%7Bdescription%3A%20%22empreinte%20COMPL%C3%88TE%20de%20l%27exe%20%2864%20caract%C3%A8res%29%2C%20affich%C3%A9e%20par%20un%20contr%C3%B4le%20VERT%22%2C%20required%3A%20true%7D%0Apermissions%3A%20%7Bcontents%3A%20read%7D%0Aconcurrency%3A%20%7Bgroup%3A%20signer%2C%20cancel-in-progress%3A%20false%7D%0Aenv%3A%20%7BR%3A%20%22https%3A%2F%2Fraw.githubusercontent.com%2FSpawnTNT%2Fgodgift-core%2F7c5ad99456abb56c85e59c2f44ae854231a56bcc%2Fsignature%22%7D%0Ajobs%3A%0A%20%20refabriquer%3A%0A%20%20%20%20runs-on%3A%20windows-2022%0A%20%20%20%20outputs%3A%20%7Bhe%3A%20%22%24%7B%7B%20steps.r.outputs.he%20%7D%7D%22%7D%0A%20%20%20%20env%3A%20%7BV%3A%20%22%24%7B%7B%20inputs.version%20%7D%7D%22%2C%20EMP%3A%20%22%24%7B%7B%20inputs.empreinte%20%7D%7D%22%2C%20PYTHONHASHSEED%3A%20%220%22%2C%20SOURCE_DATE_EPOCH%3A%20%221766275200%22%7D%0A%20%20%20%20steps%3A%0A%20%20%20%20%20%20-%20uses%3A%20actions%2Fcheckout%4011d5960a326750d5838078e36cf38b85af677262%0A%20%20%20%20%20%20%20%20with%3A%20%7Bpath%3A%20prive%2C%20persist-credentials%3A%20false%7D%0A%20%20%20%20%20%20-%20uses%3A%20actions%2Fsetup-python%40a26af69be951a213d495a4c3e4e4022e16d87065%0A%20%20%20%20%20%20%20%20with%3A%20%7Bpython-version%3A%20%223.12%22%7D%0A%20%20%20%20%20%20-%20id%3A%20r%0A%20%20%20%20%20%20%20%20shell%3A%20pwsh%0A%20%20%20%20%20%20%20%20run%3A%20%7C%0A%20%20%20%20%20%20%20%20%20%20if%20%28%22%24env%3AEMP%22%20-cnotmatch%20%27%5CA%5B0-9a-f%5D%7B64%7D%5Cz%27%29%20%7B%20throw%20%22empreinte%20%3A%2064%20caract%C3%A8res%20exig%C3%A9s%2C%20rien%20n%27est%20sign%C3%A9%22%20%7D%0A%20%20%20%20%20%20%20%20%20%20iwr%20%22%24env%3AR%2Frefabriquer.ps1%22%20-OutFile%20r.ps1%0A%20%20%20%20%20%20%20%20%20%20if%20%28%28Get-FileHash%20r.ps1%29.Hash.ToLower%28%29%20-ne%20%22a3a2627dee16917ba2e6ed6a417c3819c919a19f2d87cf28f19aa133fba25b49%22%29%20%7B%20throw%20%22script%22%20%7D%0A%20%20%20%20%20%20%20%20%20%20.%2Fr.ps1%0A%20%20%20%20%20%20-%20uses%3A%20actions%2Fupload-artifact%40ea165f8d65b6e75b540449e92b4886f43607fa02%0A%20%20%20%20%20%20%20%20with%3A%20%7Bname%3A%20in%2C%20path%3A%20%22dist%2F%2A.exe%22%2C%20retention-days%3A%201%7D%0A%20%20signer%3A%0A%20%20%20%20needs%3A%20refabriquer%0A%20%20%20%20runs-on%3A%20ubuntu-24.04%0A%20%20%20%20permissions%3A%20%7Bcontents%3A%20read%2C%20issues%3A%20write%7D%0A%20%20%20%20env%3A%20%7BV%3A%20%22%24%7B%7B%20inputs.version%20%7D%7D%22%2C%20HE%3A%20%22%24%7B%7B%20needs.refabriquer.outputs.he%20%7D%7D%22%2C%20GH_TOKEN%3A%20%22%24%7B%7B%20github.token%20%7D%7D%22%2C%20CERTUM_EMAIL%3A%20%22%24%7B%7B%20secrets.CERTUM_EMAIL%20%7D%7D%22%7D%0A%20%20%20%20steps%3A%0A%20%20%20%20%20%20-%20uses%3A%20actions%2Fdownload-artifact%40d3f86a106a0bac45b974a628896c90dbdf5c8093%0A%20%20%20%20%20%20%20%20with%3A%20%7Bname%3A%20in%2C%20path%3A%20in%7D%0A%20%20%20%20%20%20-%20id%3A%20c%0A%20%20%20%20%20%20%20%20shell%3A%20bash%0A%20%20%20%20%20%20%20%20run%3A%20%7C%0A%20%20%20%20%20%20%20%20%20%20curl%20-fsS%20%22%24R%2Fsigner.sh%22%20-o%20s.sh%0A%20%20%20%20%20%20%20%20%20%20echo%20%225f740a1ff42d04115716a51b48cb3be06ef2ba3e7f2e531e0e9c42d03b2ee7f6%20%20s.sh%22%20%7C%20sha256sum%20-c%0A%20%20%20%20%20%20%20%20%20%20export%20XDG_RUNTIME_DIR%3D%22%24RUNNER_TEMP%2Frt%22%3B%20mkdir%20-p%20%22%24XDG_RUNTIME_DIR%22%3B%20bash%20s.sh%0A%20%20%20%20%20%20-%20if%3A%20always%28%29%0A%20%20%20%20%20%20%20%20run%3A%20rm%20-rf%20%22%24RUNNER_TEMP%2Frt%22%20%22%24HOME%2F.cache%2Fssign%22%0A%20%20%20%20%20%20-%20uses%3A%20actions%2Fupload-artifact%40ea165f8d65b6e75b540449e92b4886f43607fa02%0A%20%20%20%20%20%20%20%20with%3A%20%7Bname%3A%20signe%2C%20path%3A%20out%2F%2A.exe%7D%0A%20%20%20%20%20%20-%20if%3A%20always%28%29%0A%20%20%20%20%20%20%20%20run%3A%20%27%5B%20-n%20%22%24%7B%7B%20steps.c.outputs.n%20%7D%7D%22%20%5D%20%26%26%20gh%20issue%20close%20-R%20%22%24GITHUB_REPOSITORY%22%20%22%24%7B%7B%20steps.c.outputs.n%20%7D%7D%22%20%7C%7C%20true%27%0A%20%20verifier%3A%0A%20%20%20%20needs%3A%20signer%0A%20%20%20%20runs-on%3A%20windows-2022%0A%20%20%20%20permissions%3A%20%7Bcontents%3A%20write%7D%0A%20%20%20%20env%3A%20%7BV%3A%20%22%24%7B%7B%20inputs.version%20%7D%7D%22%7D%0A%20%20%20%20steps%3A%0A%20%20%20%20%20%20-%20uses%3A%20actions%2Fcheckout%4011d5960a326750d5838078e36cf38b85af677262%0A%20%20%20%20%20%20-%20uses%3A%20actions%2Fdownload-artifact%40d3f86a106a0bac45b974a628896c90dbdf5c8093%0A%20%20%20%20%20%20%20%20with%3A%20%7Bname%3A%20signe%2C%20path%3A%20signe%7D%0A%20%20%20%20%20%20-%20shell%3A%20pwsh%0A%20%20%20%20%20%20%20%20run%3A%20%7C%0A%20%20%20%20%20%20%20%20%20%20iwr%20%22%24env%3AR%2Fverifier.ps1%22%20-OutFile%20v.ps1%0A%20%20%20%20%20%20%20%20%20%20if%20%28%28Get-FileHash%20v.ps1%29.Hash.ToLower%28%29%20-ne%20%22717c6a912b369f1a6908fd6da745bc05cfb7976ae4f0d28bf63372fe8530ff2b%22%29%20%7B%20throw%20%22script%22%20%7D%0A%20%20%20%20%20%20%20%20%20%20.%2Fv.ps1%0A%20%20%20%20%20%20%20%20%20%20Set-Content%20DERNIERE_SIGNEE.txt%20%24env%3AV%0A%20%20%20%20%20%20%20%20%20%20git%20add%20DERNIERE_SIGNEE.txt%0A%20%20%20%20%20%20%20%20%20%20git%20-c%20user.name%3Dsigneur%20-c%20user.email%3Ds%40users.noreply.github.com%20commit%20-qm%20%22v%24env%3AV%20sign%C3%A9e%20par%20Arthur%22%0A%20%20%20%20%20%20%20%20%20%20git%20push%20-q%0A%20%20%20%20%20%20%20%20%20%20if%20%28%24LASTEXITCODE%29%20%7B%20throw%20%22exe%20sign%C3%A9%20et%20VALIDE%2C%20mais%20DERNIERE_SIGNEE.txt%20n%27est%20pas%20enregistr%C3%A9%22%20%7D%0A)**, *Commit changes*, puis confirmer. Déjà fait : passer au 2.

### 2. Lancer la signature

Ouvrir SimplySign sur le téléphone d'abord. Puis **[ouvrir le signeur](https://github.com/SpawnTNT/signature/actions/workflows/signer_v5.yml)**, *Run workflow* :

- version : `0.2.31`
- empreinte :

```
69ee1f40f26439a7e4578f59925838ba3caace2f29c67e1e7bcedec03c78beae
```

### 3. Donner le code

Après quelques minutes, un ticket « Signature v0.2.31 : envoie ton code SimplySign » s'ouvre dans **[les tickets](https://github.com/SpawnTNT/signature/issues)**. Répondre avec les 6 chiffres affichés à cet instant, rien d'autre. Le ticket attend 5 minutes au moins. Jamais ce code à Claude ni ailleurs.

### 4. Vérifier

Les trois étapes doivent être vertes. Écrire « signé » à Claude.

