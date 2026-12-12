-- Em quais cidades o dia varia mais entre a mínima e a máxima?
SELECT city,
       ROUND(AVG(temp_max_c - temp_min_c), 1) AS amplitude_media_c,
       MAX(temp_max_c) AS maior_maxima_c,
       MIN(temp_min_c) AS menor_minima_c
FROM ${db}.clima_diario
GROUP BY city
ORDER BY amplitude_media_c DESC
