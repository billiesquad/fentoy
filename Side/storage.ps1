# Windows Storage module backend for Fentoy Side. No user text is executed.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$req = ConvertFrom-Json -InputObject $env:SIDE_REQUEST
$number = [int]$req.device
$basic = 'ebd0a0a2-b9e5-4433-87c0-68b6b72699c7'
function Get-SideDisk {
    $disk = Get-Disk -Number $number
    if ($disk.PartitionStyle -ne 'GPT' -or $disk.IsOffline -or $disk.IsReadOnly -or
        $disk.HealthStatus -ne 'Healthy' -or !$disk.Guid -or $disk.BusType -in @('USB','Spaces','iSCSI')) {
        throw 'Use an online, healthy GPT disk on this PC.'
    }
    $parts = @(Get-Partition -DiskNumber $number | Sort-Object PartitionNumber | ForEach-Object {
        [ordered]@{
            number = $_.PartitionNumber
            offset = $_.Offset
            size = $_.Size
            guid = ([guid]$_.Guid).ToString()
            kind = ([guid]$_.GptType).ToString()
            name = ''
            attrs = [int]($_.IsSystem -or $_.IsBoot -or $_.IsReadOnly -or $_.IsHidden -or $_.IsOffline)
        }
    })
    if ($parts.Count -eq 0) { throw 'Choose an existing GPT disk.' }
    return [ordered]@{
        id = ([guid]$disk.Guid).ToString()
        model = $disk.FriendlyName
        size = $disk.Size
        parts = $parts
        free = $disk.LargestFreeExtent
        slots = [Math]::Max(0,128 - $parts.Count)
    }
}
function Get-SidePartition($entry) {
    $snapshot = Get-SideDisk
    $matched = @($snapshot.parts | Where-Object { $_.guid -eq $entry.guid })
    if ($snapshot.id -ne $entry.disk -or $matched.Count -ne 1 -or
        $matched[0].kind -ne $basic -or $matched[0].attrs -ne 0 -or
        $matched[0].offset -ne $entry.offset -or $matched[0].size -ne $entry.size) {
        throw 'Side identity check failed.'
    }
    $part = Get-Partition -DiskNumber $number -PartitionNumber $matched[0].number
    if (([guid]$part.Guid).ToString() -ne $entry.guid -or $part.IsBoot -or $part.IsSystem -or
        $part.IsHidden -or $part.IsReadOnly -or $part.IsOffline -or !$part.DriveLetter -or
        ($part.AccessPaths | Where-Object { $_ -match '^[A-Za-z]:\\.' })) {
        throw 'Cannot use protected partitions or partitions with directory mount points.'
    }
    return $part
}
function Test-SideVolume($part) {
    $volume = $part | Get-Volume
    if ($volume.FileSystemLabel -cne 'FENTOYSIDE' -or $volume.FileSystem -ne 'FAT32' -or
        $volume.DriveLetter -ne $part.DriveLetter -or $volume.HealthStatus -ne 'Healthy') {
        throw 'Expected a healthy FENTOYSIDE volume with its own drive letter.'
    }
}
function Invoke-SideOperation {
    $snap = Get-SideDisk
    switch ($req.action) {
        'inspect' { return $snap }
        'create' {
            if ($snap.id -ne $req.before.id -or $snap.free -lt $req.size -or
                $req.size -lt 512MB -or $req.size -gt 32GB -or
                ($snap.parts | ConvertTo-Json -Compress) -cne ($req.before.parts | ConvertTo-Json -Compress)) {
                throw 'Disk layout changed. Start over.'
            }
            if (Get-Volume -FileSystemLabel 'FENTOYSIDE' -ErrorAction SilentlyContinue) {
                throw 'A Side volume is already present.'
            }
            $new = New-Partition -DiskNumber $number -Size $req.size -GptType "{$basic}" -AssignDriveLetter
            $id = ([guid]$new.Guid).ToString()
            if (!$id -or $id -in $snap.parts.guid -or $new.Size -ne $req.size) {
                throw 'New partition identity check failed. Stopped before formatting.'
            }
            foreach ($old in $snap.parts) {
                if ($new.Offset -lt ($old.offset + $old.size) -and ($new.Offset + $new.Size) -gt $old.offset) {
                    throw 'Overlapping partitions. Stopped before formatting.'
                }
            }
            $entry = @{disk=$snap.id; guid=$id; size=$req.size; offset=$new.Offset}
            $part = Get-SidePartition $entry
            $vol = $part | Get-Volume
            if ($vol.FileSystem -and $vol.FileSystem -ne 'RAW') {
                throw 'Existing filesystem detected. Stopped before formatting.'
            }
            $null = Format-Volume -Partition $part -FileSystem FAT32 -NewFileSystemLabel 'FENTOYSIDE' -Confirm:$false
            $part = Get-SidePartition $entry
            Test-SideVolume $part
            return @{guid=$id; offset=$new.Offset; drive=[string]$part.DriveLetter}
        }
        'verify' {
            $part = Get-SidePartition $req.entry
            Test-SideVolume $part
            if ($req.drive -ne $part.DriveLetter) { throw 'Drive letter changed.' }
            return $true
        }
        'remove' {
            $part = Get-SidePartition $req.entry
            Test-SideVolume $part
            $root = "$($part.DriveLetter):\"
            if ($root -eq $env:SystemDrive + '\' -or (Get-CimInstance Win32_PageFileUsage |
                    Where-Object { $_.Name -like "$root*" })) { throw 'System volume in use.' }
            $file = Get-Item -LiteralPath ($root + 'SIDE.ID')
            if ($file.Length -gt 1024 -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                throw 'Invalid Side marker.'
            }
            $saved = Get-Content -Raw -LiteralPath $file.FullName | ConvertFrom-Json
            foreach ($key in @('disk','guid','offset','size','nonce')) {
                if (!$saved.$key -or $saved.$key -cne $req.entry.$key) { throw 'Receipt mismatch.' }
            }
            $part = Get-SidePartition $req.entry
            $part | Remove-Partition -Confirm:$false
            return $true
        }
        default { throw 'Unknown operation.' }
    }
}
Invoke-SideOperation | ConvertTo-Json -Depth 5 -Compress
