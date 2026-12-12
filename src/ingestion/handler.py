"""Lambda de ingestão: busca a previsão horária do Open-Meteo e grava o JSON bruto no S3.

O Open-Meteo é uma API pública e gratuita, sem chave. Cada execução grava um arquivo por
cidade em `s3://<raw>/open_meteo/dt=<data>/city=<cidade>.json`, sem transformar nada:
a camada raw guarda exatamente o que a fonte respondeu.

A função é idempotente: rodar duas vezes no mesmo dia sobrescreve os mesmos arquivos.
"""

from __future__ import annotations

import json
import logging
import os
import time
import urllib.parse
import urllib.request
from datetime import UTC, date, datetime

logger = logging.getLogger()
logger.setLevel(logging.INFO)

API_URL = "https://api.open-meteo.com/v1/forecast"
HOURLY_VARIABLES = ["temperature_2m", "relative_humidity_2m", "precipitation", "wind_speed_10m"]

# Capitais brasileiras usadas no estudo (latitude, longitude).
CITIES = {
    "sao_paulo": (-23.55, -46.63),
    "rio_de_janeiro": (-22.91, -43.17),
    "belo_horizonte": (-19.92, -43.94),
    "curitiba": (-25.43, -49.27),
    "porto_alegre": (-30.03, -51.23),
    "salvador": (-12.97, -38.50),
    "recife": (-8.05, -34.88),
    "fortaleza": (-3.72, -38.54),
    "manaus": (-3.12, -60.02),
    "brasilia": (-15.79, -47.88),
}


def build_url(lat: float, lon: float, day: date) -> str:
    params = {
        "latitude": lat,
        "longitude": lon,
        "hourly": ",".join(HOURLY_VARIABLES),
        "timezone": "America/Sao_Paulo",
        "start_date": day.isoformat(),
        "end_date": day.isoformat(),
    }
    return f"{API_URL}?{urllib.parse.urlencode(params)}"


def fetch_json(url: str, retries: int = 3, backoff: float = 2.0) -> dict:
    """GET com nova tentativa e espera crescente: APIs públicas falham de vez em quando."""
    for attempt in range(1, retries + 1):
        try:
            with urllib.request.urlopen(url, timeout=20) as response:
                return json.loads(response.read())
        except Exception:
            if attempt == retries:
                raise
            logger.warning("tentativa %s falhou para %s", attempt, url)
            time.sleep(backoff**attempt)
    raise RuntimeError("inalcançável")


def validate_payload(payload: dict) -> None:
    """Falha cedo se a fonte mudar de formato, em vez de gravar lixo no lake."""
    hourly = payload.get("hourly")
    if not isinstance(hourly, dict) or "time" not in hourly:
        raise ValueError("resposta sem bloco 'hourly.time'")
    size = len(hourly["time"])
    for variable in HOURLY_VARIABLES:
        if len(hourly.get(variable, [])) != size:
            raise ValueError(f"variável {variable} com tamanho diferente de 'time'")


def object_key(prefix: str, day: date, city: str) -> str:
    return f"{prefix}/dt={day.isoformat()}/city={city}.json"


def ingest(day: date, bucket: str, s3_client, fetch=fetch_json, prefix: str = "open_meteo") -> dict:
    written = []
    for city, (lat, lon) in CITIES.items():
        payload = fetch(build_url(lat, lon, day))
        validate_payload(payload)
        payload["_ingestion"] = {
            "city": city,
            "ingested_at": datetime.now(UTC).isoformat(),
            "source": API_URL,
        }
        key = object_key(prefix, day, city)
        s3_client.put_object(
            Bucket=bucket,
            Key=key,
            Body=json.dumps(payload).encode("utf-8"),
            ContentType="application/json",
        )
        written.append(key)
    logger.info("gravados %s arquivos para %s", len(written), day)
    return {"dt": day.isoformat(), "files": len(written), "bucket": bucket}


def lambda_handler(event, context):
    import boto3  # disponível no runtime da Lambda

    day = date.fromisoformat(event["dt"]) if event and event.get("dt") else date.today()
    return ingest(day, os.environ["RAW_BUCKET"], boto3.client("s3"))
