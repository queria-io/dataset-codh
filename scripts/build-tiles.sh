#!/usr/bin/env bash
#
# 基準日ごとの市区町村の境界 (city.boundaries) を、地図で使うベクタタイル (PMTiles) にして
# このデータセットのアセットに入れる。
#
# Queria の公開 DuckLake から決めた基準日の境界を書き出し、tippecanoe で 1 つの PMTiles にする。
# レイヤーは基準日ごとに city_YYYYMMDD、属性は id (geoshape_city_id)・code (その時点の
# 市区町村コード、無ければ省く)・name (郡または市と市区町村名)。地物は落とさない。
# 元のデータセットは更新されないので、定期実行はしない。基準日を変えたときだけ作り直す。
#
# できたファイルは data/assets/<sha256>.pmtiles に置き、pipelines/boundary_tiles.csv に 1 行追加する。
# そのあと scripts/build.sh を流すと、fdl push がファイルをアップロードし、city.boundary_tiles の
# 行が指すアセットとして https://data.queria.io/datasets/queria/codh/assets/<sha256> から配られる。
#
# 使い方:
#   scripts/build-tiles.sh                       # 作って data/assets と boundary_tiles.csv に入れる
#   FDL_TOKEN=... scripts/build.sh               # 新しいバージョンにして push する
#
# 必要なもの: uv、tippecanoe、tile-join、pmtiles CLI
set -euo pipefail

# 地図に出す基準日。国土地理院の年代別空中写真 (1945〜1990 年) の年代に合わせ、
# 国土数値情報由来で全国を覆う時点を選んでいる
DATES="1950-10-01 1965-10-01 1975-10-01 1980-10-01 1985-10-01"
DATA="https://data.queria.io/datasets/queria"
WORK_DIR="${TMPDIR:-/tmp}/codh-tiles"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
LIST="${REPO}/pipelines/boundary_tiles.csv"
# ズームは queria-web の今の市区町村の境界タイル (city: 4〜12) と同じ
MIN_ZOOM=4
MAX_ZOOM=12

for cmd in uv tippecanoe tile-join pmtiles; do
  command -v "$cmd" >/dev/null || { echo "${cmd} が要ります" >&2; exit 1; }
done

name="city-boundaries-$(date -u +%Y%m%d)"
mkdir -p "$WORK_DIR"
cd "$WORK_DIR"

echo "==> 境界を書き出す"
uv run --quiet --with 'duckdb>=1.4,<2' python - "$DATA" $DATES <<'PY'
import sys, duckdb
data, *dates = sys.argv[1:]
c = duckdb.connect()
c.sql("INSTALL spatial; LOAD spatial; INSTALL ducklake; INSTALL httpfs")
c.sql(f"ATTACH 'ducklake:{data}/codh/metadata.db' AS codh (READ_ONLY)")
for d in dates:
    c.sql(f"""COPY (
      SELECT geoshape_city_id AS id, city_code AS code,
        concat_ws(' ', county_or_city, name) AS name, geometry
      FROM codh.city.boundaries WHERE reference_date = DATE '{d}' ORDER BY id
    ) TO 'city_{d.replace("-", "")}.geojsonl' (FORMAT GDAL, DRIVER 'GeoJSONSeq')""")
    n = c.sql(f"SELECT count(*) FROM codh.city.boundaries WHERE reference_date = DATE '{d}'").fetchone()[0]
    print(f"{d}: {n}")
PY

echo "==> タイルにする"
common=(--force --no-feature-limit --no-tile-size-limit --detect-shared-borders
  --no-tiny-polygon-reduction -P -q "-Z${MIN_ZOOM}" "-z${MAX_ZOOM}")
parts=()
for d in $DATES; do
  layer="city_${d//-/}"
  tippecanoe "${common[@]}" -o "${layer}.pmtiles" -l "$layer" "${layer}.geojsonl"
  parts+=("${layer}.pmtiles")
done
tile-join --force -q --no-tile-size-limit -n "codh city boundaries" \
  -N "CODH 歴史的行政区域データセットβ版の市区町村の境界 (${DATES})" -o "${name}.pmtiles" "${parts[@]}"
pmtiles show "${name}.pmtiles" >/dev/null
echo "==> 生成: ${WORK_DIR}/${name}.pmtiles ($(du -h "${name}.pmtiles" | cut -f1))"

if command -v sha256sum >/dev/null; then
  sha256="$(sha256sum "${name}.pmtiles" | cut -d' ' -f1)"
else
  sha256="$(shasum -a 256 "${name}.pmtiles" | cut -d' ' -f1)"
fi
if grep -q ",${sha256}," "$LIST"; then
  echo "==> 同じ中身のファイルが既に ${LIST#"$REPO"/} にあります" >&2
  exit 0
fi
mkdir -p "${REPO}/data/assets"
cp "${name}.pmtiles" "${REPO}/data/assets/${sha256}.pmtiles"
bytes="$(wc -c <"${name}.pmtiles" | tr -d ' ')"
echo "${name}.pmtiles,${DATES},${MIN_ZOOM},${MAX_ZOOM},${sha256},${bytes},$(date -u +%Y-%m-%dT%H:%M:%S+00:00)" >>"$LIST"
echo "==> data/assets/${sha256}.pmtiles に置き、${LIST#"$REPO"/} に追加しました"
echo "==> scripts/build.sh で push すると https://data.queria.io/datasets/queria/codh/assets/${sha256} から配られます"
