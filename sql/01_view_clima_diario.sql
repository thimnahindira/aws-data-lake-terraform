-- Resumo diário por cidade. Rode uma vez para criar a view.
CREATE OR REPLACE VIEW ${db}.clima_diario AS
SELECT
  city,
  dt,
  ROUND(MIN(temperatura_c), 1)   AS temp_min_c,
  ROUND(MAX(temperatura_c), 1)   AS temp_max_c,
  ROUND(AVG(temperatura_c), 1)   AS temp_media_c,
  ROUND(SUM(precipitacao_mm), 1) AS chuva_total_mm,
  ROUND(AVG(umidade_pct), 0)     AS umidade_media_pct,
  ROUND(MAX(vento_kmh), 1)       AS vento_max_kmh,
  COUNT(*)                       AS horas_com_leitura
FROM ${db}.weather_hourly
GROUP BY city, dt
