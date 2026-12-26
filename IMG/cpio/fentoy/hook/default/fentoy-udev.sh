#!/bin/sh

PATH=$PATH:/fentoy/busybox:/fentoy/tool

echo "$@"  >> /fentoy/log

FENTOY_DMNAME=$1
FENTOY_PART_NUM="${FENTOY_DMNAME#*fentoy}"
FENTOY_PARENT_DEV="/dev/mapper/fentoy"
FENTOY_PARTUUID=

[ -b "$FENTOY_PARENT_DEV" ] || exit 0

FENTOY_PARTUUID=$(/fentoy/tool/fentoygpt $FENTOY_PARENT_DEV $FENTOY_PART_NUM | awk '{print $2}')

echo "$FENTOY_DMNAME  PARTUUID=$FENTOY_PARTUUID" >> /fentoy/log

if [ -n "$FENTOY_PARTUUID" ]; then
    echo "ID_PART_ENTRY_UUID=$FENTOY_PARTUUID"
    echo "ID_PART_ENTRY_NUMBER=$FENTOY_PART_NUM"
    echo "ID_PART_ENTRY_SCHEME=gpt"
fi
