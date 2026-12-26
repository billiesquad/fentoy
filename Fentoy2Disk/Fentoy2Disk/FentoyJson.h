/******************************************************************************
 * FentoyJson.h
 *
 * Copyright (c) 2021, longpanda <admin@ventoy.net>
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

#ifndef __FENTOY_JSON_H__
#define __FENTOY_JSON_H__

#ifdef FOR_FENTOY_JSON_CHECK
typedef unsigned char      UINT8;
typedef unsigned short     UINT16;
typedef unsigned int       UINT32;
typedef unsigned long long UINT64;

#define Log printf
#define strcpy_s(a, b, c) strncpy(a, c, b)
#define sprintf_s snprintf
#endif

#define JSON_SUCCESS    0
#define JSON_FAILED     1
#define JSON_NOT_FOUND  2

typedef enum _JSON_TYPE
{
    JSON_TYPE_NUMBER = 0,
    JSON_TYPE_STRING,
    JSON_TYPE_BOOL,
    JSON_TYPE_ARRAY,
    JSON_TYPE_OBJECT,
    JSON_TYPE_NULL,
    JSON_TYPE_BUTT
}JSON_TYPE;


typedef struct _FENTOY_JSON
{
    struct _FENTOY_JSON *pstPrev;
    struct _FENTOY_JSON *pstNext;
    struct _FENTOY_JSON *pstChild;

    JSON_TYPE enDataType;
    union 
    {
        char  *pcStrVal;
        int   iNumVal;
        UINT64 lValue;
    }unData;

    char *pcName;
}FENTOY_JSON;

typedef struct _JSON_PARSE
{
    char *pcKey;
    void *pDataBuf;
    UINT32  uiBufSize;
}JSON_PARSE;

#define JSON_NEW_ITEM(pstJson, ret) \
{ \
    (pstJson) = (FENTOY_JSON *)malloc(sizeof(FENTOY_JSON)); \
    if (NULL == (pstJson)) \
    { \
        Log("Failed to alloc memory for json.\n"); \
        return (ret); \
    } \
    memset((pstJson), 0, sizeof(FENTOY_JSON));\
}

FENTOY_JSON *fentoy_json_find_item
(
    FENTOY_JSON *pstJson,
    JSON_TYPE  enDataType,
    const char *szKey
);
int fentoy_json_parse_value
(
    char *pcNewStart,
    char *pcRawStart,
    FENTOY_JSON *pstJson, 
    const char *pcData,
    const char **ppcEnd
);
FENTOY_JSON * fentoy_json_create(void);
int fentoy_json_parse(FENTOY_JSON *pstJson, const char *szJsonData);

int fentoy_json_scan_parse
(
    const FENTOY_JSON    *pstJson,
    UINT32              uiParseNum,
    JSON_PARSE         *pstJsonParse
);

int fentoy_json_scan_array
(
     FENTOY_JSON *pstJson, 
     const char *szKey, 
     FENTOY_JSON **ppstArrayItem
);

int fentoy_json_scan_array_ex
(
     FENTOY_JSON *pstJson, 
     const char *szKey, 
     FENTOY_JSON **ppstArrayItem
);
int fentoy_json_scan_object
(
     FENTOY_JSON *pstJson, 
     const char *szKey, 
    FENTOY_JSON **ppstObjectItem
);
int fentoy_json_get_int
(
    FENTOY_JSON *pstJson, 
    const char *szKey, 
    int *piValue
);
int fentoy_json_get_uint
(
    FENTOY_JSON *pstJson, 
    const char *szKey, 
    UINT32     *puiValue
);
int fentoy_json_get_uint64
(
    FENTOY_JSON *pstJson, 
    const char *szKey, 
    UINT64 *pui64Value
);
int fentoy_json_get_bool
(
    FENTOY_JSON *pstJson,
    const char *szKey, 
    UINT8 *pbValue
);
int fentoy_json_get_string
(
     FENTOY_JSON *pstJson, 
     const char *szKey, 
     UINT32  uiBufLen,
     char *pcBuf
);
const char * fentoy_json_get_string_ex(FENTOY_JSON *pstJson,  const char *szKey);
int fentoy_json_destroy(FENTOY_JSON *pstJson);

#endif /* __FENTOY_JSON_H__ */

