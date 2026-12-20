# Creates the Lehrerzeit release key and android/key.properties.
# The password is typed by you and is only stored in key.properties.
param(
    [string]$Project = (Split-Path $PSScriptRoot -Parent),
    [string]$Keystore = (Join-Path $env:USERPROFILE 'lehrerzeit-release.jks')
)
$ErrorActionPreference = 'Stop'
$keytool = 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe'
$props = Join-Path $Project 'android\key.properties'

foreach ($f in $Keystore, $props) {
    if (Test-Path -LiteralPath $f) { throw "Existiert bereits, nichts wurde geaendert: $f" }
}

function Read-Secret($prompt) {
    $s = Read-Host $prompt -AsSecureString
    (New-Object System.Net.NetworkCredential('', $s)).Password
}
$pw = Read-Secret 'Neues Passwort (mind. 12 Zeichen, ohne Leerzeichen und Umlaute)'
if ($pw -cnotmatch '^[\x21-\x7E]{12,}$') { throw 'Passwort ungeeignet: mind. 12 Zeichen, keine Leerzeichen oder Umlaute.' }
if ($pw -cne (Read-Secret 'Passwort wiederholen')) { throw 'Die Passwoerter stimmen nicht ueberein.' }

$env:LZ_KEY_PW = $pw
try {
    & $keytool -genkeypair -keystore $Keystore -storetype PKCS12 -alias upload -keyalg RSA -keysize 4096 -validity 10000 -dname 'CN=Lehrerzeit' -storepass:env LZ_KEY_PW
    if ($LASTEXITCODE -ne 0) { throw 'keytool ist fehlgeschlagen.' }
} finally {
    Remove-Item Env:\LZ_KEY_PW
}

$escaped = $pw.Replace('\', '\\')
$text = "storePassword=$escaped`nkeyPassword=$escaped`nkeyAlias=upload`nstoreFile=$($Keystore.Replace('\', '/'))`n"
[IO.File]::WriteAllText($props, $text, [Text.Encoding]::ASCII)
Write-Host "Fertig. Schluessel: $Keystore"
Write-Host 'Bitte jetzt Schluesseldatei und Passwort getrennt sichern.'
