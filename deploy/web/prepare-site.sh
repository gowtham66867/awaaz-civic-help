#!/usr/bin/env sh
set -eu

rm -rf site
mkdir -p site
cp -R ../../build/web/. site/

# Browser assets are public. Keep the Gemini credential out of the web build.
rm -f site/assets/.env
