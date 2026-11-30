{# 地図で使う境界のベクタタイル (PMTiles)。1 行が 1 つのファイルで、ファイルはアセット #}

select
    name,
    reference_dates,
    min_zoom,
    max_zoom,
    sha256,
    bytes,
    'application/vnd.pmtiles' as media_type,
    created_at
from {{ ref('stg_boundary_tiles') }}
order by created_at
