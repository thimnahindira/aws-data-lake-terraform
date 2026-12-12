"""Glue job: transforma o JSON bruto do Open-Meteo em Parquet particionado na camada curated.

Bruto: um documento por cidade e dia, com listas paralelas (hora, temperatura, ...).
Curado: uma linha por cidade e hora, tipada, em Parquet particionado por `dt` e `city`,
pronto para o Athena ler só as partições que a consulta pede.

As funções de transformação ficam neste arquivo e são testadas com Spark local; as
importações do Glue só acontecem dentro de `main()`.
"""

from __future__ import annotations

import sys

from pyspark.sql import DataFrame
from pyspark.sql import functions as F

VARIABLES = ["temperature_2m", "relative_humidity_2m", "precipitation", "wind_speed_10m"]
RENAME = {
    "temperature_2m": "temperatura_c",
    "relative_humidity_2m": "umidade_pct",
    "precipitation": "precipitacao_mm",
    "wind_speed_10m": "vento_kmh",
}


def flatten_hourly(raw: DataFrame) -> DataFrame:
    """Transforma as listas paralelas de `hourly` em uma linha por hora."""
    zipped = F.arrays_zip(
        F.col("hourly.time").alias("time"), *[F.col(f"hourly.{v}").alias(v) for v in VARIABLES]
    )
    exploded = raw.select(
        F.col("_ingestion.city").alias("city"),
        F.col("latitude").cast("double").alias("latitude"),
        F.col("longitude").cast("double").alias("longitude"),
        F.explode(zipped).alias("h"),
    )
    return exploded.select(
        "city",
        "latitude",
        "longitude",
        F.to_timestamp("h.time", "yyyy-MM-dd'T'HH:mm").alias("hora_local"),
        *[F.col(f"h.{v}").cast("double").alias(RENAME[v]) for v in VARIABLES],
    ).withColumn("dt", F.date_format("hora_local", "yyyy-MM-dd"))


def quality_filter(df: DataFrame) -> tuple[DataFrame, DataFrame]:
    """Separa linhas plausíveis de leituras impossíveis (sensor ou API com problema)."""
    ok = (
        F.col("hora_local").isNotNull()
        & F.col("temperatura_c").between(-20, 55)
        & F.col("umidade_pct").between(0, 100)
        & (F.col("precipitacao_mm") >= 0)
        & (F.col("vento_kmh") >= 0)
    )
    ok = F.coalesce(ok, F.lit(False))
    return df.filter(ok), df.filter(~ok)


def main() -> None:
    from awsglue.context import GlueContext  # noqa: F401  (só existe no Glue)
    from awsglue.utils import getResolvedOptions
    from pyspark.context import SparkContext

    args = getResolvedOptions(sys.argv, ["raw_path", "curated_path", "rejected_path", "dt"])
    spark = GlueContext(SparkContext.getOrCreate()).spark_session
    spark.conf.set("spark.sql.sources.partitionOverwriteMode", "dynamic")

    raw = spark.read.option("multiLine", "true").json(f"{args['raw_path']}/dt={args['dt']}/")
    valid, rejected = quality_filter(flatten_hourly(raw))

    # Sobrescrita dinâmica: reprocessar um dia troca só as partições daquele dia.
    valid.write.mode("overwrite").partitionBy("dt", "city").parquet(args["curated_path"])
    rejected.write.mode("overwrite").partitionBy("dt").json(args["rejected_path"])
    print(f"dt={args['dt']} válidas={valid.count()} rejeitadas={rejected.count()}")


if __name__ == "__main__":
    main()
