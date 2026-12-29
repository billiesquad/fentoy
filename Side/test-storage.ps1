# Storage operations below are in-memory mocks. No disks are opened.
$ErrorActionPreference = 'Stop'
$script:mockId = [guid]::NewGuid().ToString()
$basic = 'ebd0a0a2-b9e5-4433-87c0-68b6b72699c7'
$old = [pscustomobject]@{Offset=1MB; Size=70GB; PartitionNumber=1; Guid=[guid]::NewGuid()
    IsBoot=$true; GptType=$basic; DriveLetter='C'}
$script:parts = @($old)
$script:formatted = $false
$script:removed = $false
$script:queries = 0
$script:partQueries = 0
function Get-Disk($Number) {
    $script:queries++
    if ($null -eq $Number) {
        foreach ($i in 0..7) {
            [pscustomobject]@{ Number=$i; Guid=[guid]::NewGuid(); NumberOfPartitions=2
                PartitionStyle='GPT'; HealthStatus='Healthy'; IsOffline=($i -eq 1)
                BusType=$(if ($i -eq 2) {'USB'} else {'SATA'})
                FriendlyName="Mock $i"; Size=100GB; LargestFreeExtent=25GB }
        }
        return
    }
    [pscustomobject]@{ Guid=$script:mockId; PartitionStyle='GPT'; HealthStatus='Healthy'
        FriendlyName='Mock disk'; Size=100GB; LargestFreeExtent=25GB }
}
function Get-Partition($DiskNumber, $PartitionNumber) {
    $script:partQueries++
    if ($PartitionNumber) { return $script:parts[$PartitionNumber - 1] }
    $script:parts
}
function Get-Volume {
    param([Parameter(ValueFromPipeline)]$Partition, $FileSystemLabel)
    process {
        if (!$FileSystemLabel) {
            if ($script:formatted) {
                [pscustomobject]@{ FileSystem='FAT32'; FileSystemLabel='FENTOYSIDE'
                    HealthStatus='Healthy'; DriveLetter='T' }
            } else { [pscustomobject]@{FileSystem='RAW'} }
        }
    }
}
function New-Partition($DiskNumber, $Size, $GptType, [switch]$AssignDriveLetter) {
    $script:parts += [pscustomobject]@{Offset=71GB; Size=$Size; PartitionNumber=2
        Guid=[guid]::NewGuid(); GptType=$GptType; DriveLetter='T'}
    $script:parts[1]
}
function Format-Volume($Partition, $FileSystem, $NewFileSystemLabel, $Confirm) {
    if ($Partition -ne $script:parts[1] -or $FileSystem -ne 'FAT32') { throw 'Wrong target.' }
    $script:formatted = $true
}
function Get-CimInstance { return $null }
function Get-Item($LiteralPath) {
    if ($LiteralPath -ne 'T:\SIDE.ID') { throw 'Unexpected marker path.' }
    [pscustomobject]@{ Length=100; Attributes=0; FullName=$LiteralPath }
}
function Get-Content($LiteralPath,[switch]$Raw) {
    if ($LiteralPath -ne 'T:\SIDE.ID') { throw 'Unexpected read.' }
    $script:marker
}
function Remove-Partition {
    param([Parameter(ValueFromPipeline)]$Partition, $Confirm)
    process {
        if ($Partition -ne $script:parts[1]) { throw 'Wrong removal target.' }
        $script:removed = $true
    }
}
function Invoke-Mock($request) {
    $request.device='99'
    $env:SIDE_REQUEST=$request | ConvertTo-Json -Depth 7 -Compress
    # Match the packaged app, including the static source and the environment request.
    $code = [scriptblock]::Create([IO.File]::ReadAllText("$PSScriptRoot/storage.ps1"))
    & $code | ConvertFrom-Json
}
$list = (Invoke-Mock @{action='list'}).disks
if ($script:queries -ne 1 -or $script:partQueries -or ($list.device -join ',') -ne '0,3,4,5,6,7' -or
    $list[0].slots -ne 126 -or $list[0].free -ne 25GB) { throw 'Discovery regression.' }
$before = Invoke-Mock @{action='inspect'}
$result = Invoke-Mock @{action='create'; before=$before; size=512MB}
if (!$script:formatted) { throw 'Expected a format.' }
$entry = @{disk=$script:mockId; guid=$result.guid; size=512MB; offset=$result.offset; nonce='test'}
$null = Invoke-Mock @{action='verify'; entry=$entry; drive='T'}
$script:marker='{}'
try { Invoke-Mock @{action='remove'; entry=$entry} }
catch { if ($_.Exception.Message -notmatch 'Receipt mismatch') { throw } }
if ($script:removed) { throw 'Bad marker accepted.' }
$script:marker=$entry | ConvertTo-Json
$null = Invoke-Mock @{action='remove';entry=$entry}
if (!$script:removed) { throw 'Removal failed.' }
'Windows mock storage tests passed.'
