$ErrorActionPreference = 'Stop'
$rev = 'ba3013d72a8419a22c758cc51c44e04ac7ea565b'
$base = "https://raw.githubusercontent.com/IBM/plex/$rev/packages"
$folder = '.lin/tmp/fonts'
New-Item -ItemType Directory -Path $folder -Force | Out-Null

function Get-InstrumentDigest([string]$path) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $file = (Resolve-Path -LiteralPath $path).Path
        return [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes($file))).Replace('-', '')
    } finally {
        $sha.Dispose()
    }
}

function Get-InstrumentFont([string]$family, [string]$fileName, [string]$digest) {
    $target = Join-Path $folder $fileName
    if (!(Test-Path -LiteralPath $target) -or (Get-InstrumentDigest $target) -ne $digest) {
        curl.exe -fSL --retry 2 -o $target "$base/$family/fonts/complete/ttf/$fileName"
        if ($LASTEXITCODE -ne 0) { throw "Download failed for $fileName" }
    }
    if ((Get-InstrumentDigest $target) -ne $digest) { throw "SHA256 mismatch for $fileName" }
}

Get-InstrumentFont 'plex-sans' 'IBMPlexSans-SemiBold.ttf' 'C51119B25F4A296DA2B66EDF3201B9AA1735091ED7EFC1FCA0313346F3851A4D'
Get-InstrumentFont 'plex-mono' 'IBMPlexMono-SemiBold.ttf' 'F04D7C488DDF7D1FA99F2574EFC3406EA4CBE17BB1AF3A1AB960F84D0C96A172'
