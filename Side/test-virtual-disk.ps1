# Windows hosted runner only. Never accept a device or filename as input.
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted' -or !$env:RUNNER_TEMP) {
    throw 'Only run on a disposable GitHub-hosted Windows runner.'
}
$dir = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
$null = New-Item -ItemType Directory -Path $dir
$path = Join-Path $dir 'side.vhdx'
$spec = Join-Path $dir 'image.txt'
"create vdisk file=""$path"" maximum=1536 type=expandable" | Set-Content -Encoding ascii $spec
diskpart.exe /s $spec
if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $path)) { throw 'Virtual disk creation failed.' }
function Get-FixtureDisk {
    $image = Get-DiskImage -ImagePath $path
    if (!$image.Attached -or $image.ImagePath -ne $path) { throw 'Detached image.' }
    $target = @($image | Get-Disk)
    if ($target.Count -ne 1 -or $target[0].IsBoot -or $target[0].IsSystem -or
        $target[0].BusType -ne 'File Backed Virtual' -or $target[0].Size -ne 1536MB) {
        throw 'Not the expected disposable virtual disk.'
    }
    return $target[0]
}
function Invoke-Fixture([string]$action, [string[]]$options, [switch]$ExpectFailure) {
    $d = Get-FixtureDisk
    if ($d.Guid -ne $diskId -or $d.Number -ne $number) { throw 'Fixture changed.' }
    $lines = python "$PSScriptRoot/__main__.py" $action $number @options
    if (($LASTEXITCODE -ne 0) -ne $ExpectFailure.IsPresent) {
        throw "Unexpected exit $LASTEXITCODE during $action"
    }
    return $lines
}
$null = Mount-DiskImage -ImagePath $path -StorageType VHDX -NoDriveLetter
try {
    $disk = Get-FixtureDisk
    if ($disk.PartitionStyle -ne 'RAW') { throw 'Expected a blank image.' }
    $disk | Initialize-Disk -PartitionStyle GPT
    $disk = Get-FixtureDisk
    $diskId = $disk.Guid
    $number = $disk.Number
    if (!$diskId) { throw 'Missing test disk ID.' }
    $original = $disk | New-Partition -Size 96MB
    $originalId = $original.Guid
    # Inert file fixtures exercise the storage and copy paths only.
    $iso = Join-Path $dir 'fixture.iso'
    $bytes = [byte[]]::new(1MB)
    [Text.Encoding]::ASCII.GetBytes('CD001').CopyTo($bytes, 32769)
    [IO.File]::WriteAllBytes($iso, $bytes)
    [Text.Encoding]::ASCII.GetBytes('MZ').CopyTo($bytes, 0)
    [IO.File]::WriteAllBytes("$PSScriptRoot/side.efi", $bytes)
    $state = (Invoke-Fixture inspect) -join [Environment]::NewLine | ConvertFrom-Json
    $suffix = $state.id.Substring($state.id.Length - 8)
    Invoke-Fixture create @($iso, '--confirm', 'WRONG') -ExpectFailure
    Invoke-Fixture create @($iso, '--confirm', "CREATE $suffix")
    $side = @(Get-FixtureDisk | Get-Partition | Where-Object { $_.Size -eq 512MB })
    if ($side.Count -ne 1 -or !$side[0].DriveLetter) { throw 'Missing test partition.' }
    $root = "$($side[0].DriveLetter):\"
    if ((Get-FileHash -LiteralPath ($root + 'ISO\boot.iso')).Hash -ne (Get-FileHash $iso).Hash) {
        throw 'ISO copy differs.'
    }
    $marker = Join-Path $root 'SIDE.ID'
    $saved = [IO.File]::ReadAllBytes($marker)
    [IO.File]::WriteAllText($marker, '{}')
    Invoke-Fixture remove @('--confirm', "DELETE $suffix") -ExpectFailure
    [IO.File]::WriteAllBytes($marker, $saved)
    Invoke-Fixture remove @('--confirm', "DELETE $suffix")
    $after = @(Get-FixtureDisk | Get-Partition)
    if ($originalId -notin $after.Guid -or $side[0].Guid -in $after.Guid) {
        throw 'Unexpected partition layout after removal.'
    }
    'Windows VHDX creation, copy, refusal and removal passed.'
} finally {
    Dismount-DiskImage -ImagePath $path
}
