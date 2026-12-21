# Signature GodGift Core, étape 1 (Windows). Entrées par variables d'environnement, jamais interpolées dans le script.
# V = version saisie par Arthur ; EMP = début de l'empreinte de l'exe testé (16 à 64 hex), recopié par Arthur depuis le verdict VERT du labo.
$ErrorActionPreference = "Stop"
if ($env:V -notmatch '^\d{1,3}\.\d{1,3}\.\d{1,3}$') { throw "version invalide" }
if ($env:EMP -notmatch '^[0-9a-f]{16,64}$') { throw "empreinte saisie invalide (16 à 64 caractères hexadécimaux)" }
$j = Invoke-RestMethod "https://raw.githubusercontent.com/SpawnTNT/godgift-core/main/signature/A_SIGNER.json"
$ha = "$($j.sha256_archive)"; $he = "$($j.sha256_exe_teste)"
if ("$($j.version)" -ne $env:V) { throw "la version saisie n'est pas celle du dossier public : rien n'est signé" }
if ($ha -notmatch '^[0-9a-f]{64}$' -or $he -notmatch '^[0-9a-f]{64}$') { throw "dossier public invalide" }
if (-not $he.StartsWith($env:EMP)) { throw "L'EMPREINTE SAISIE PAR ARTHUR N'EST PAS CELLE DU DOSSIER : rien n'est signé" }
# Anti-retour en arrière : la version doit dépasser la dernière signée (fichier du dépôt privé d'Arthur).
$der = if (Test-Path "privé/DERNIERE_SIGNEE.txt") { (Get-Content "privé/DERNIERE_SIGNEE.txt" -Raw).Trim() } else { "0.0.0" }
if ([version]$env:V -le [version]$der) { throw "v$($env:V) n'est pas plus récente que la dernière signée (v$der) : rien n'est signé" }
New-Item -ItemType Directory -Force -Path src, vide | Out-Null
Invoke-WebRequest "https://www.angedeleau.com/telecharger/GodGift_Core_v$($env:V)_mac_linux.tar.gz" -OutFile src\a.tgz -MaximumRedirection 0
if ((Get-FileHash src\a.tgz).Hash.ToLower() -ne $ha) { throw "archive publiée différente du dossier" }
tar xzf src\a.tgz -C src
Invoke-WebRequest "https://raw.githubusercontent.com/SpawnTNT/godgift-core/6b8f999bc493794f1714937b870cb693db4a7185/signature/requirements-fabrique.txt" -OutFile r.txt
if ((Get-FileHash r.txt).Hash.ToLower() -ne "b6d68c16b36dbaf33a59f6bd714297207fa59a831c20d80fb5c0296fd172ced8") { throw "outils" }
python -m pip install --disable-pip-version-check --require-hashes --no-deps -r r.txt
$d = "$PWD\src\GodGift_Core_v$($env:V)"; $n = "GodGift_Core_v$($env:V)"
Push-Location vide   # labo : PyInstaller lancé depuis un dossier vide (aucun module de l'archive chargé)
python -m PyInstaller --noconfirm --clean --onefile --console --name $n --distpath ..\dist --workpath ..\b --specpath ..\s `
  --add-data "$d\godgift.py;." --add-data "$d\LOIS.txt;." --add-data "$d\cockpit.html;." --add-data "$d\onboarding.html;." --add-data "$d\MANIFEST.sha256;." "$d\godgift.py"
if ($LASTEXITCODE -ne 0) { throw "PyInstaller" }
Pop-Location
$s = (Get-FileHash "dist\$n.exe").Hash.ToLower()
if ($s -ne $he) { throw "L'EXE REFABRIQUÉ ($s) N'EST PAS L'EXE TESTÉ ($he) : rien n'est signé" }
"he=$he" >> $env:GITHUB_OUTPUT
"## Prêt à signer : v$($env:V), exe ``$he`` (identique à l'exe testé, refabriqué ici)" >> $env:GITHUB_STEP_SUMMARY
