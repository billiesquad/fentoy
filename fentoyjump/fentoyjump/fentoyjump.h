/******************************************************************************
* fentoyjump.h
*
* Copyright (c) 2020, longpanda <admin@ventoy.net>
*
* This program is free software; you can redistribute it and/or
* modify it under the terms of the GNU General Public License as
* published by the Free Software Foundation; either version 3 of the
* License, or (at your option) any later version.
*
* This program is distributed in the hope that it will be useful, but
* WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
* General Public License for more details.
*
* You should have received a copy of the GNU General Public License
* along with this program; if not, see <http://www.gnu.org/licenses/>.
*
*/
#ifndef __FENTOYJUMP_H__
#define __FENTOYJUMP_H__

#pragma comment( linker, "/subsystem:\"windows\" /entry:\"mainCRTStartup\"" ) 

#define SIZE_1MB   (1024 * 1024)
#define FENTOY_EFI_PART_SIZE   (32 * SIZE_1MB)

#define FENTOY_GUID { 0x77772020, 0x2e77, 0x6576, { 0x6e, 0x74, 0x6f, 0x79, 0x2e, 0x6e, 0x65, 0x74 }}

#pragma pack(1)

typedef struct fentoy_guid
{
	UINT32   data1;
	UINT16   data2;
	UINT16   data3;
	UINT8    data4[8];
}fentoy_guid;


typedef struct fentoy_os_param
{
	fentoy_guid  guid;             // FENTOY_GUID
	UINT8        chksum;           // checksum

	UINT8   fentoy_disk_guid[16];
	UINT64  fentoy_disk_size;       // disk size in bytes
	UINT16  fentoy_disk_part_id;    // begin with 1
	UINT16  fentoy_disk_part_type;  // 0:exfat   1:ntfs  other: reserved
	char    fentoy_img_path[384];   // It seems to be enough, utf-8 format
	UINT64  fentoy_img_size;        // image file size in bytes

	/*
	* Fentoy will write a copy of fentoy_image_location data into runtime memory
	* this is the physically address and length of that memory.
	* Address 0 means no such data exist.
	* Address will be aligned by 4KB.
	*
	*/
	UINT64  fentoy_img_location_addr;
	UINT32  fentoy_img_location_len;

	UINT64  fentoy_reserved[4];     // Internal use by fentoy

    UINT8   fentoy_disk_signature[4];

	UINT8   reserved[27];
}fentoy_os_param;

typedef struct fentoy_windows_data
{
    char auto_install_script[384];
    char injection_archive[384];
    UINT8 windows11_bypass_check;

    UINT32 auto_install_len;
    
    UINT8 windows11_bypass_nro;

    UINT8 reserved[255 - 5];

    /* auto install script file data ... + auto_install_len */
    /* ...... */

    
}fentoy_windows_data;



typedef struct PART_TABLE
{
	UINT8  Active; // 0x00  0x80

	UINT8  StartHead;
	UINT16 StartSector : 6;
	UINT16 StartCylinder : 10;

	UINT8  FsFlag;

	UINT8  EndHead;
	UINT16 EndSector : 6;
	UINT16 EndCylinder : 10;

	UINT32 StartSectorId;
	UINT32 SectorCount;
}PART_TABLE;

typedef struct MBR_HEAD
{
	UINT8 BootCode[446];
	PART_TABLE PartTbl[4];
	UINT8 Byte55;
	UINT8 ByteAA;
}MBR_HEAD;

typedef struct FENTOY_GPT_HDR
{
	CHAR   Signature[8]; /* EFI PART */
	UINT8  Version[4];
	UINT32 Length;
	UINT32 Crc;
	UINT8  Reserved1[4];
	UINT64 EfiStartLBA;
	UINT64 EfiBackupLBA;
	UINT64 PartAreaStartLBA;
	UINT64 PartAreaEndLBA;
	GUID   DiskGuid;
	UINT64 PartTblStartLBA;
	UINT32 PartTblTotNum;
	UINT32 PartTblEntryLen;
	UINT32 PartTblCrc;
	UINT8  Reserved2[420];
}FENTOY_GPT_HDR;

typedef struct FENTOY_GPT_PART_TBL
{
	GUID   PartType;
	GUID   PartGuid;
	UINT64 StartLBA;
	UINT64 LastLBA;
	UINT64 Attr;
	UINT16 Name[36];
}FENTOY_GPT_PART_TBL;

typedef struct FENTOY_GPT_INFO
{
	MBR_HEAD MBR;
	FENTOY_GPT_HDR Head;
	FENTOY_GPT_PART_TBL PartTbl[128];
}FENTOY_GPT_INFO;



#pragma pack()


typedef struct VarDiskInfo
{
    UINT64 Capacity;
    int BusType;
    BOOL RemovableMedia;
    BYTE DeviceType;
    CHAR VendorId[128];
    CHAR ProductId[128];
    CHAR ProductRev[128];
    CHAR SerialNumber[128];
}VarDiskInfo;

typedef struct IsoId
{
    CHAR SystemId[64];
    CHAR VolumeId[64];
    CHAR PulisherId[256];
    CHAR PreparerId[256];
}IsoId;

#define SAFE_CLOSE_HANDLE(handle) \
{\
	if (handle != INVALID_HANDLE_VALUE) \
	{\
		CloseHandle(handle); \
		(handle) = INVALID_HANDLE_VALUE; \
	}\
}

#define safe_sprintf(dst, fmt, ...) sprintf_s(dst, sizeof(dst), fmt, __VA_ARGS__)
#define safe_strcpy(dst, src)  strcpy_s(dst, sizeof(dst), src)


#define LASTERR     GetLastError()

int unxz(unsigned char *in, int in_size,
    int(*fill)(void *dest, unsigned int size),
    int(*flush)(void *src, unsigned int size),
    unsigned char *out, int *in_used,
    void(*error)(char *x));

void Log(const char* Fmt, ...);
int SetupMonNroStart(const char* isopath);
BOOL IsFileExist(const char* Fmt, ...);
BOOL IsDirExist(const char* Fmt, ...);

#endif
