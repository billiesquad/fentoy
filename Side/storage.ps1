# Windows Storage module backend for Fentoy Side. No user text is executed.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$req = ConvertFrom-Json -InputObject $env:SIDE_REQUEST
$number = [int]$req.device
$basic = 'ebd0a0a2-b9e5-4433-87c0-68b6b72699c7'
function Test-SideDisk($disk) {
    return ($disk.PartitionStyle -eq 'GPT' -and !$disk.IsOffline -and !$disk.IsReadOnly -and
        $disk.HealthStatus -eq 'Healthy' -and $disk.Guid -and $disk.BusType -notin @('USB','Spaces','iSCSI'))
}
function Get-SideDisk {
    $disk = Get-Disk -Number $number
    if (!(Test-SideDisk $disk)) { throw 'Use an online, healthy GPT disk on this PC.' }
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
function Assert-Snapshot($snap, $before) {
    if ($snap.id -ne $before.id -or
        ($snap.parts | ConvertTo-Json -Compress) -cne ($before.parts | ConvertTo-Json -Compress)) {
        throw 'Disk layout changed. Start over.'
    }
}
function Find-ShrinkVolume($snap, [long]$size, $reasons) {
    if ($snap.free -ge $size) { return }
    # Suspended protection can still mean encrypted data.
    try {
        $encrypted = @(Get-CimInstance -Namespace root/CIMV2/Security/MicrosoftVolumeEncryption -ClassName Win32_EncryptableVolume)
    } catch {
        $reasons.Add("Windows could not check BitLocker status. $($_.Exception.Message)")
        return
    }
    $choices = foreach ($record in $snap.parts) {
        if ($record.kind -ne $basic) { continue }
        $part = Get-Partition -DiskNumber $number -PartitionNumber $record.number
        if (([guid]$part.Guid).ToString() -ne $record.guid -or
            $part.IsSystem -or $part.IsHidden -or $part.IsReadOnly -or $part.IsOffline -or
            !$part.DriveLetter -or ($part.AccessPaths | Where-Object { $_ -match '^[A-Za-z]:\\.' })) {
            $reasons.Add("Partition $($record.number) is protected or lacks a dedicated drive letter.")
            continue
        }
        $letter = [string]$part.DriveLetter + ':'
        try {
            $vol = $part | Get-Volume
            if ($vol.FileSystem -ne 'NTFS' -or $vol.HealthStatus -ne 'Healthy') {
                $reasons.Add("$letter requires healthy NTFS. Found $($vol.FileSystem) ($($vol.HealthStatus)).")
                continue
            }
            if ($vol.SizeRemaining -lt $size + 1024MB) {
                $reasons.Add("$letter needs $($size/1MB) MiB plus 1 GiB of free space to keep after resizing.")
                continue
            }
            if ($part.Offset % 1MB) {
                $reasons.Add("$letter has an unsupported partition alignment.")
                continue
            }
            $match = @($encrypted | Where-Object DriveLetter -eq $letter)
            if ($match.Count -ne 1) {
                $reasons.Add("$letter Windows could not verify BitLocker status.")
                continue
            }
            $status = Invoke-CimMethod -InputObject $match[0] -MethodName GetConversionStatus
            if ($status.ReturnValue -ne 0 -or $null -eq $status.ConversionStatus) {
                $reasons.Add("$letter Windows could not read BitLocker status (code $($status.ReturnValue)).")
                continue
            }
            if ($status.ConversionStatus -ne 0) {
                $state = switch ($status.ConversionStatus) {
                    1 { 'encrypted' }
                    2 { 'being encrypted' }
                    3 { 'being decrypted' }
                    4 { 'partially encrypted (paused)' }
                    5 { 'partially decrypted (paused)' }
                    default { 'in an unknown state' }
                }
                $reasons.Add("$letter BitLocker reports the volume is $state. Side skips it when resizing.")
                continue
            }
            $limits = Get-PartitionSupportedSize -DiskNumber $number -PartitionNumber $record.number
            $target = [long]([Math]::Floor(($part.Size - $size)/1MB)*1MB)
            if ($target -lt ($limits.SizeMin + 16MB)) {
                $limit = [math]::Max(0, [math]::Floor(($part.Size-$limits.SizeMin)/1MB)-16)
                $reasons.Add("$letter Windows permits $limit MiB of shrink space after the safety margin.")
                continue
            }
            [ordered]@{ guid=$record.guid; number=$record.number; target=$target
                label=($letter + ' ' + $vol.FileSystemLabel).Trim(); boot=[bool]$part.IsBoot
                spare=($target-$limits.SizeMin) }
        } catch { $reasons.Add("$letter $($_.Exception.Message)") }
    }
    $choices | Sort-Object { $_.boot }, @{Expression={$_.spare}; Descending=$true}, { $_.number } |
        Select-Object -First 1
}
function Invoke-SideOperation {
    if ($req.action -eq 'list') {
        $disks = @(foreach ($disk in (Get-Disk | Sort-Object Number)) {
            if (!(Test-SideDisk $disk)) { continue }
            try {
                # Discovery only. Review and writes always fetch a fresh, complete snapshot.
                if (!$disk.NumberOfPartitions) { continue }
                @{ device=[string]$disk.Number; id=([guid]$disk.Guid).ToString()
                   model=$disk.FriendlyName; size=$disk.Size; free=$disk.LargestFreeExtent
                   slots=[Math]::Max(0,128 - [int]$disk.NumberOfPartitions) }
            } catch { continue }
        })
        return @{disks=$disks}
    }
    $snap = Get-SideDisk
    $reasons = [Collections.Generic.List[string]]::new()
    switch ($req.action) {
        'inspect' { return $snap }
        'plan_resize' {
            Assert-Snapshot $snap $req.before
            $choice = Find-ShrinkVolume $snap $req.size $reasons
            return @{resize=$choice; reasons=$reasons.ToArray()}
        }
        'create' {
            Assert-Snapshot $snap $req.before
            if ($req.size -lt 512MB -or $req.size -gt 32GB -or !$snap.slots) {
                throw 'Invalid Side partition size or no free GPT slots.'
            }
            if (Get-Volume -FileSystemLabel 'FENTOYSIDE' -ErrorAction SilentlyContinue) {
                throw 'A Side volume is already present.'
            }
            $placement = @{}
            if ($req.resize) {
                $choice = Find-ShrinkVolume $snap $req.size $reasons
                if (!$choice -or $choice.guid -ne $req.resize.guid -or
                    $choice.target -ne $req.resize.target -or $choice.label -ne $req.resize.label) {
                    throw 'Resize plan changed. Review it again.'
                }
                Assert-Snapshot (Get-SideDisk) $snap
                $old = $snap.parts | Where-Object guid -eq $choice.guid
                Resize-Partition -DiskNumber $number -PartitionNumber $choice.number -Size $choice.target
                $after = Get-SideDisk
                $old.size = $choice.target
                Assert-Snapshot $after $snap
                $snap = $after
                $placement.Offset = $old.offset + $old.size
            } elseif ($snap.free -lt $req.size) {
                throw 'Unallocated space changed. Review the disk again.'
            }
            $new = New-Partition -DiskNumber $number -Size $req.size -GptType "{$basic}" -AssignDriveLetter @placement
            $id = ([guid]$new.Guid).ToString()
            if (!$id -or $id -in $snap.parts.guid -or $new.Size -ne $req.size -or ($placement.Count -and $new.Offset -ne $placement.Offset)) {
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
