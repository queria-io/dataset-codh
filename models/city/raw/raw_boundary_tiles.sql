{# 境界のタイルの記録 (pipelines/boundary_tiles.csv、scripts/build-tiles.sh が書く)。書いたままの形 #}

select *
from read_csv(
    'pipelines/boundary_tiles.csv',
    header = true,
    columns = {
        name: 'varchar', reference_dates: 'varchar', min_zoom: 'integer', max_zoom: 'integer',
        sha256: 'varchar', bytes: 'bigint', created_at: 'varchar'
    }
)
