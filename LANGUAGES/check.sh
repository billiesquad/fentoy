#!/bin/sh

FENTOY_PATH=$1

if [ ! -f $FENTOY_PATH/LANGUAGES/languages.json ]; then
    exit 1
fi

gcc -DFOR_FENTOY_JSON_CHECK $FENTOY_PATH/Fentoy2Disk/Fentoy2Disk/FentoyJson.c -I $FENTOY_PATH/Fentoy2Disk/Fentoy2Disk/ -o checkjson

RET=0

./checkjson $FENTOY_PATH/LANGUAGES/languages.json
ret=$?
if [ $ret -eq 0 ]; then
    for i in $(ls $FENTOY_PATH/INSTALL/grub/menu); do
        echo "check INSTALL/grub/menu/$i ..."
        ./checkjson $FENTOY_PATH/INSTALL/grub/menu/$i
        ret=$?
        if [ $ret -ne 0 ]; then
            echo "INSTALL/grub/menu/$i invalid json format"
            break
        fi
    done
else
    echo "languages.json invalid json format"
fi

rm -f ./checkjson
[ $ret -eq 0 ]

