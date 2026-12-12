-- Ranking de chuva acumulada nos últimos 30 dias (depende da view clima_diario).
SELECT city, ROUND(SUM(chuva_total_mm), 1) AS chuva_30d_mm,
       COUNT_IF(chuva_total_mm >= 10) AS dias_com_chuva_forte
FROM ${db}.clima_diario
WHERE dt >= CAST(current_date - INTERVAL '30' DAY AS varchar)
GROUP BY city
ORDER BY chuva_30d_mm DESC
