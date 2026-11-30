{# 境界のタイルの記録を型付けする。基準日は空白区切りの文字列から日付の配列にする #}

select
    name,
    cast(string_split(reference_dates, ' ') as date[]) as reference_dates,
    min_zoom,
    max_zoom,
    sha256,
    bytes,
    cast(created_at as timestamptz) as created_at
from {{ ref('raw_boundary_tiles') }}
