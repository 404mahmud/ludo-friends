# Creates the release signing key for Ludo Friends.
#
# Run it once, from the project folder:
#   powershell -ExecutionPolicy Bypass -File tools\create_signing_key.ps1
#
# It asks for a password (not shown as you type), then writes:
#   android\upload-keystore.jks   the key itself
#   android\key.properties        where the key is and its password
#   android\signing-fingerprint.txt  the key's public SHA-256 fingerprint
# The first two stay out of git. BACK THEM UP somewhere safe (a USB stick or
# a password manager): without them you can never publish an update.

$ErrorActionPreference = 'Stop'
$android = Join-Path $PSScriptRoot '..\android' | Resolve-Path
$keystore = Join-Path $android 'upload-keystore.jks'
$props = Join-Path $android 'key.properties'
$keytool = 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe'

if (Test-Path $keystore) {
    Write-Host "A key already exists at $keystore. Not replacing it." -ForegroundColor Yellow
    exit 1
}
if (-not (Test-Path $keytool)) {
    Write-Host "keytool not found at $keytool" -ForegroundColor Red
    exit 1
}

$plain = $null
while ($true) {
    $p1 = Read-Host 'Choose a password for the signing key (at least 8 characters)' -AsSecureString
    $p2 = Read-Host 'Type it again' -AsSecureString
    $a = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($p1))
    $b = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($p2))
    if ($a -ne $b) { Write-Host 'They did not match, try again.' -ForegroundColor Yellow; continue }
    if ($a.Length -lt 8) { Write-Host 'Use at least 8 characters.' -ForegroundColor Yellow; continue }
    if ($a -match '[\\\r\n]') { Write-Host 'Please avoid backslashes.' -ForegroundColor Yellow; continue }
    $plain = $a
    break
}

# Pass the password through an environment variable so it never appears on
# a command line.
$env:LUDO_KEY_PASS = $plain
try {
    & $keytool -genkeypair -keystore $keystore -storetype PKCS12 -alias upload `
        -keyalg RSA -keysize 2048 -validity 10000 `
        -storepass:env LUDO_KEY_PASS -keypass:env LUDO_KEY_PASS `
        -dname 'CN=Ludo Friends, O=Ludo Friends'
    if ($LASTEXITCODE -ne 0) { throw 'keytool failed' }

    $text = @(
        'storeFile=upload-keystore.jks'
        'keyAlias=upload'
        "storePassword=$plain"
        "keyPassword=$plain"
    ) -join "`n"
    [IO.File]::WriteAllText($props, $text + "`n")

    $list = & $keytool -list -v -keystore $keystore -alias upload -storepass:env LUDO_KEY_PASS
    $sha = ($list | Select-String 'SHA256:').Line.Trim() -replace '^SHA256:\s*', ''
    [IO.File]::WriteAllText((Join-Path $android 'signing-fingerprint.txt'), $sha + "`n")
}
finally {
    Remove-Item Env:LUDO_KEY_PASS -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host 'Signing key created.' -ForegroundColor Green
Write-Host "Back up these two files somewhere safe:"
Write-Host "  $keystore"
Write-Host "  $props"
