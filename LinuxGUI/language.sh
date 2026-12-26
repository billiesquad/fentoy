#!/bin/bash

FENTOY_PATH=$PWD/../

echo "checking languages.json ..."
sh $FENTOY_PATH/LANGUAGES/check.sh $FENTOY_PATH || exit 1

echo "generating languages.json ..."

echo "var fentoy_language_data = " > languages.js
cat $FENTOY_PATH/LANGUAGES/languages.json  >> languages.js
echo ";" >> languages.js

dos2unix languages.js

rm -f WebUI/static/js/languages.js
mv languages.js WebUI/static/js/

echo "====== SUCCESS =========="
