-- Checagem de qualidade de um dia: cada cidade deveria ter 24 horas.
-- Troque a data. A partition projection faz o Athena ler só esse dia.
SELECT
  city,
  COUNT(*)                                        AS horas,
  COUNT_IF(temperatura_c IS NULL)                 AS temperaturas_nulas,
  CASE WHEN COUNT(*) = 24 THEN 'ok' ELSE 'incompleto' END AS status
FROM ${db}.weather_hourly
WHERE dt = '2026-12-01'
GROUP BY city
ORDER BY status DESC, city
