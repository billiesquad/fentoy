#include <windows.h>
#include "Fentoy2Disk.h"
#include "DiskService.h"

extern int PSHELL_GetPartitionNumber(int PhyDrive, UINT64 Offset);

static BOOL VDS_RunPS(const char *Cmd)
{
	CHAR CmdBuf[1024];
	STARTUPINFOA Si;
	PROCESS_INFORMATION Pi;
	const char *ps = "C:\\Windows\\system32\\WindowsPowerShell\\v1.0\\powershell.exe";

	if (GetFileAttributesA(ps) == INVALID_FILE_ATTRIBUTES)
	{
		return FALSE;
	}

	ZeroMemory(&Si, sizeof(Si));
	Si.cb = sizeof(Si);
	Si.dwFlags |= STARTF_USESHOWWINDOW;
	Si.wShowWindow = SW_HIDE;
	ZeroMemory(&Pi, sizeof(Pi));

	sprintf_s(CmdBuf, sizeof(CmdBuf), "\"%s\" -NoProfile -Command \"&{ %s }\"", ps, Cmd);
	Log("VDS_RunPS <%s>", CmdBuf);

	if (!CreateProcessA(NULL, CmdBuf, NULL, NULL, FALSE, 0, NULL, NULL, &Si, &Pi))
	{
		return FALSE;
	}

	WaitForSingleObject(Pi.hProcess, INFINITE);
	CHECK_CLOSE_HANDLE(Pi.hProcess);
	CHECK_CLOSE_HANDLE(Pi.hThread);

	return TRUE;
}

BOOL VDS_IsLastAvaliable(void)
{
	return FALSE;
}

BOOL VDS_CleanDisk(int DriveIndex)
{
	(void)DriveIndex;
	return FALSE;
}

BOOL VDS_DeleteAllPartitions(int DriveIndex)
{
	CHAR CmdBuf[512];
	sprintf_s(CmdBuf, sizeof(CmdBuf), "Get-Partition -DiskNumber %d | Remove-Partition -Confirm:$false", DriveIndex);
	return VDS_RunPS(CmdBuf);
}

BOOL VDS_DeleteFentoyEFIPartition(int DriveIndex, UINT64 EfiPartOffset)
{
	(void)DriveIndex;
	(void)EfiPartOffset;
	return FALSE;
}

BOOL VDS_ChangeFentoyEFIAttr(int DriveIndex, UINT64 Offset, UINT64 Attr)
{
	int Part;
	CHAR CmdBuf[512];

	Part = PSHELL_GetPartitionNumber(DriveIndex, Offset);
	if (Part < 0)
	{
		return FALSE;
	}

	sprintf_s(CmdBuf, sizeof(CmdBuf), "Set-Partition -DiskNumber %d -PartitionNumber %d -GptAttributes 0x%llx -Confirm:$false",
		DriveIndex, Part, (unsigned long long)Attr);
	return VDS_RunPS(CmdBuf);
}

BOOL VDS_ChangeFentoyEFI2ESP(int DriveIndex, UINT64 Offset)
{
	(void)DriveIndex;
	(void)Offset;
	return FALSE;
}

BOOL VDS_ChangeFentoyEFI2Basic(int DriveIndex, UINT64 Offset)
{
	(void)DriveIndex;
	(void)Offset;
	return FALSE;
}

BOOL VDS_ShrinkVolume(int DriveIndex, const char* VolumeGuid, CHAR DriveLetter, UINT64 OldBytes, UINT64 ReduceBytes)
{
	(void)DriveIndex;
	(void)VolumeGuid;
	(void)DriveLetter;
	(void)OldBytes;
	(void)ReduceBytes;
	return FALSE;
}

BOOL VDS_FormatVolume(char DriveLetter, int fs, DWORD ClusterSize)
{
	(void)DriveLetter;
	(void)fs;
	(void)ClusterSize;
	return FALSE;
}
