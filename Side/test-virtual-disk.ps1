# Windows hosted runner only. Never accept a device or filename as input.
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted' -or !$env:RUNNER_TEMP) {
    throw 'Only run on a disposable GitHub-hosted Windows runner.'
}
$dir = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
$null = New-Item -ItemType Directory -Path $dir
$path = Join-Path $dir 'side.vhdx'
$spec = Join-Path $dir 'image.txt'
"create vdisk file=""$path"" maximum=4096 type=expandable" | Set-Content -Encoding ascii $spec
diskpart.exe /s $spec
if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $path)) { throw 'Virtual disk creation failed.' }
function Get-FixtureDisk {
    $image = Get-DiskImage -ImagePath $path
    if (!$image.Attached -or $image.ImagePath -ne $path) { throw 'Detached image.' }
    $target = @($image | Get-Disk)
    if ($target.Count -ne 1 -or $target[0].IsBoot -or $target[0].IsSystem -or
        $target[0].BusType -ne 'File Backed Virtual' -or $target[0].Size -ne 4096MB) {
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
    $discovery = @"
import runpy, sys
app = runpy.run_path(sys.argv[1])
found = [d for d in app['available_disks'](False) if d['device'] == sys.argv[2]]
assert len(found) == 1 and found[0]['id'] == sys.argv[3] and found[0]['free'] >= 512 * 1048576, found
"@
    python -c $discovery "$PSScriptRoot/__main__.py" "$number" $state.id
    if ($LASTEXITCODE -ne 0) { throw 'Virtual disk discovery failed.' }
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

    # Consume all remaining space with a normal NTFS volume on the same VHDX.
    $data = Get-FixtureDisk | New-Partition -UseMaximumSize -AssignDriveLetter
    $v = Format-Volume -Partition $data -FileSystem NTFS -NewFileSystemLabel 'Side fixture' -Confirm:$false
    $sentinel = "$($data.DriveLetter):\\sentinel.txt"
    Set-Content -LiteralPath $sentinel -Value 'preserve this file'
    $hash = (Get-FileHash -LiteralPath $sentinel).Hash
    $preview = (Invoke-Fixture create @($iso)) -join [Environment]::NewLine
    $phrase = [regex]::Match($preview, 'RESIZE [a-z0-9 -]+(?=")').Value
    if (!$phrase -or $preview -notmatch 'Shrink .*Side fixture') { throw "Missing resize plan. $preview" }
    Invoke-Fixture create @($iso, '--confirm', "CREATE $suffix") -ExpectFailure
    $same = Get-FixtureDisk | Get-Partition | Where-Object Guid -eq $data.Guid
    if ($same.Size -ne $data.Size) { throw 'Resize happened without authorization.' }
    Invoke-Fixture create @($iso, '--confirm', $phrase)
    $shrunk = Get-FixtureDisk | Get-Partition | Where-Object Guid -eq $data.Guid
    $side = @(Get-FixtureDisk | Get-Partition | Where-Object Size -eq 512MB)
    $copy = "$($side[0].DriveLetter):\\ISO\\boot.iso"
    if ($side.Count -ne 1 -or $side[0].Offset -ne ($shrunk.Offset+$shrunk.Size) -or
        $data.Size-$shrunk.Size -lt 512MB -or
        (Get-FileHash $copy).Hash -ne (Get-FileHash $iso).Hash -or
        (Get-FileHash $sentinel).Hash -ne $hash) { throw 'Resize or copy verification failed.' }
    Invoke-Fixture remove @('--confirm', "DELETE $suffix")
    $removed = @(Get-FixtureDisk | Get-Partition | Where-Object Guid -eq $side[0].Guid)
    if ($removed.Count -or (Get-FileHash $sentinel).Hash -ne $hash) { throw 'Removal verification failed.' }
    'Windows VHDX NTFS resize, copy, removal and preserved sentinel passed.'
} finally {
    Dismount-DiskImage -ImagePath $path
}
