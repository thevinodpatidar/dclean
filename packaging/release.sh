#!/bin/bash
# Build dist/dclean-VERSION.tar.gz plus a .sha256. Runs tests first.
set -eu
cd "$(dirname "$0")/.."
V=$(grep -m1 '^VERSION=' dclean | cut -d= -f2)
tests/run.sh | tail -1 | grep -q 'failed 0' || { echo "tests failed, not releasing" >&2; exit 1; }
bash -n dclean
rm -rf dist && mkdir -p "dist/dclean-$V"
cp dclean README.md SECURITY.md LICENSE CHANGELOG.md "dist/dclean-$V/"
chmod 755 "dist/dclean-$V/dclean"
tar -C dist -czf "dist/dclean-$V.tar.gz" "dclean-$V"
( cd dist && shasum -a 256 "dclean-$V.tar.gz" > "dclean-$V.tar.gz.sha256" )
