# Run from the extracted Side folder. The app always requires typed confirmation.
$ErrorActionPreference = 'Stop'
$app = Join-Path $PSScriptRoot 'FentoySide.exe'
if (!(Test-Path -LiteralPath $app -PathType Leaf)) {
    throw 'Place this script beside FentoySide.exe from the same verified release.'
}
Start-Process -FilePath $app -ArgumentList '--remove' -Verb RunAs -Wait
