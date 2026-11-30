#!/usr/bin/env bash
# 境界のタイル (scripts/build-tiles.sh が作る) は data/assets に置く。fdl push がリポジトリに無いものを assets/<sha256> に上げる
mkdir -p data/assets
export FDL_ASSETS="${FDL_ASSETS:-$PWD/data/assets}"
exec "$(dirname "$0")/../shared/scripts/build-fdl.sh" "$@"
