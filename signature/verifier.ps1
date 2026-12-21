# Signature GodGift Core, étape 3 (Windows) : Windows lui-même juge la signature (Authenticode) et le signataire.
$ErrorActionPreference = "Stop"
if ($env:V -notmatch '^\d{1,3}\.\d{1,3}\.\d{1,3}$') { throw "version invalide" }
$e = "signe\GodGift_Core_v$($env:V).exe"
$sg = Get-AuthenticodeSignature $e
"statut : $($sg.Status) · signataire : $($sg.SignerCertificate.Subject)"
if ($sg.Status -ne "Valid") { throw "signature non valide pour Windows" }
if ($sg.SignerCertificate.Subject -notmatch 'CN=Arthur Benjamin MYARD') { throw "signataire inattendu" }
if ($sg.SignerCertificate.Issuer -notmatch 'Certum') { throw "émetteur inattendu" }
$s = (Get-FileHash $e).Hash.ToLower()
"sha=$s" >> $env:GITHUB_OUTPUT
"## Exe SIGNÉ (Valid, Arthur Benjamin MYARD) : ``$s``" >> $env:GITHUB_STEP_SUMMARY
