# Signature GodGift Core, étape 3 (Windows) : Windows lui-même juge la signature (Authenticode) et le signataire.
$ErrorActionPreference = "Stop"
if ($env:V -notmatch '^\d{1,3}\.\d{1,3}\.\d{1,3}$') { throw "version invalide" }
$e = "signe\GodGift_Core_v$($env:V).exe"
$sg = Get-AuthenticodeSignature $e
"statut : $($sg.Status) · signataire : $($sg.SignerCertificate.Subject)"
if ($sg.Status -ne "Valid") { throw "signature non valide pour Windows" }
# v5 (E109) : comparé au vrai certificat d'Arthur, celui des v0.2.15 et v0.2.26. À changer ici à son renouvellement.
$c = $sg.SignerCertificate
if ($c.GetNameInfo('SimpleName', $false) -cne "Open Source Developer Arthur Benjamin MYARD") { throw "signataire inattendu" }
if ($c.SerialNumber -ne "0F38CDF02576DE3D25039E63D4270995") { throw "certificat inattendu : $($c.SerialNumber)" }
if ($c.GetNameInfo('SimpleName', $true) -cne "Certum Code Signing 2021 CA") { throw "émetteur inattendu" }
if (-not $sg.TimeStamperCertificate) { throw "horodatage absent : la signature mourrait avec le certificat" }
$s = (Get-FileHash $e).Hash.ToLower()
"sha=$s" >> $env:GITHUB_OUTPUT
"## Exe SIGNÉ (Valid, Arthur Benjamin MYARD) : ``$s``" >> $env:GITHUB_STEP_SUMMARY
