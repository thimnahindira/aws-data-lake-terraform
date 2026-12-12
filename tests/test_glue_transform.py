import json
from pathlib import Path

from glue.curate_weather import flatten_hourly, quality_filter

FIXTURE = json.loads((Path(__file__).parent / "fixtures" / "open_meteo_sao_paulo.json").read_text())


def _raw(spark, payload):
    payload = dict(payload, _ingestion={"city": "sao_paulo"})
    return spark.read.json(spark.sparkContext.parallelize([json.dumps(payload)]))


def test_flatten_gives_one_row_per_hour(spark):
    df = flatten_hourly(_raw(spark, FIXTURE))
    rows = df.orderBy("hora_local").collect()
    assert len(rows) == 24
    assert rows[0]["city"] == "sao_paulo"
    assert rows[0]["dt"] == "2026-12-01"
    assert rows[21]["precipitacao_mm"] == 3.4
    assert set(df.columns) == {
        "city",
        "latitude",
        "longitude",
        "hora_local",
        "temperatura_c",
        "umidade_pct",
        "precipitacao_mm",
        "vento_kmh",
        "dt",
    }


def test_quality_filter_rejects_impossible_readings(spark):
    payload = json.loads(json.dumps(FIXTURE))
    payload["hourly"]["temperature_2m"][0] = 80.0  # impossível
    payload["hourly"]["relative_humidity_2m"][1] = None  # leitura faltando
    valid, rejected = quality_filter(flatten_hourly(_raw(spark, payload)))
    assert valid.count() == 22
    assert rejected.count() == 2
