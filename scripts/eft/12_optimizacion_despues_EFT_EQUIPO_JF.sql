-- ============================================================
-- EFT · IDY1103 · Equipo JF · Script 12: optimización, medición DESPUÉS y comparación
-- Base: SALUD360PROD · Conexión: OWNER_JF (después del script 11) · Ejecutar con F5
-- Detalle: README_scripts_EFT_EQUIPO_JF.txt
-- ============================================================

-- ------------------------------------------------------------
-- Parte 1: ejecución de las consultas (2 veces cada una)
-- ------------------------------------------------------------
-- Q1
SELECT /*+ gather_plan_statistics */ /* EFT_Q1_DESPUES */
       p.category, p.product_name,
       SUM(oi.qty * oi.unit_price) AS ingresos
FROM ep2_order_items oi
JOIN ep2_orders o   ON o.order_id = oi.order_id
JOIN ep2_products p ON p.product_id = oi.product_id
WHERE o.order_ts >= DATE '2026-10-17' - 30
  AND o.status <> 'CANCELLED'
GROUP BY p.category, p.product_name
ORDER BY ingresos DESC
FETCH FIRST 10 ROWS ONLY;

SELECT /*+ gather_plan_statistics */ /* EFT_Q1_DESPUES */
       p.category, p.product_name,
       SUM(oi.qty * oi.unit_price) AS ingresos
FROM ep2_order_items oi
JOIN ep2_orders o   ON o.order_id = oi.order_id
JOIN ep2_products p ON p.product_id = oi.product_id
WHERE o.order_ts >= DATE '2026-10-17' - 30
  AND o.status <> 'CANCELLED'
GROUP BY p.category, p.product_name
ORDER BY ingresos DESC
FETCH FIRST 10 ROWS ONLY;

-- Q2 original
SELECT /*+ gather_plan_statistics */ /* EFT_Q2_DESPUES */
       c.customer_id, c.full_name, c.city,
       (SELECT COUNT(*)
          FROM ep2_orders o
         WHERE o.customer_id = c.customer_id
           AND o.status = 'PAID') AS pedidos_pagados,
       (SELECT NVL(SUM(o.total_amount), 0)
          FROM ep2_orders o
         WHERE o.customer_id = c.customer_id
           AND o.status = 'PAID') AS monto_pagado
FROM ep2_customers c
WHERE c.segment = 'Mayorista'
ORDER BY monto_pagado DESC
FETCH FIRST 20 ROWS ONLY;

SELECT /*+ gather_plan_statistics */ /* EFT_Q2_DESPUES */
       c.customer_id, c.full_name, c.city,
       (SELECT COUNT(*)
          FROM ep2_orders o
         WHERE o.customer_id = c.customer_id
           AND o.status = 'PAID') AS pedidos_pagados,
       (SELECT NVL(SUM(o.total_amount), 0)
          FROM ep2_orders o
         WHERE o.customer_id = c.customer_id
           AND o.status = 'PAID') AS monto_pagado
FROM ep2_customers c
WHERE c.segment = 'Mayorista'
ORDER BY monto_pagado DESC
FETCH FIRST 20 ROWS ONLY;

-- Q2 reescrita (LEFT JOIN + GROUP BY)
SELECT /*+ gather_plan_statistics */ /* EFT_Q2R_DESPUES */
       c.customer_id, c.full_name, c.city,
       COUNT(o.order_id)           AS pedidos_pagados,
       NVL(SUM(o.total_amount), 0) AS monto_pagado
FROM ep2_customers c
LEFT JOIN ep2_orders o
       ON o.customer_id = c.customer_id
      AND o.status = 'PAID'
WHERE c.segment = 'Mayorista'
GROUP BY c.customer_id, c.full_name, c.city
ORDER BY monto_pagado DESC
FETCH FIRST 20 ROWS ONLY;

SELECT /*+ gather_plan_statistics */ /* EFT_Q2R_DESPUES */
       c.customer_id, c.full_name, c.city,
       COUNT(o.order_id)           AS pedidos_pagados,
       NVL(SUM(o.total_amount), 0) AS monto_pagado
FROM ep2_customers c
LEFT JOIN ep2_orders o
       ON o.customer_id = c.customer_id
      AND o.status = 'PAID'
WHERE c.segment = 'Mayorista'
GROUP BY c.customer_id, c.full_name, c.city
ORDER BY monto_pagado DESC
FETCH FIRST 20 ROWS ONLY;

-- Q3
SELECT /*+ gather_plan_statistics */ /* EFT_Q3_DESPUES */
       s.region, py.method,
       COUNT(*)       AS pagos,
       SUM(py.amount) AS monto_cobrado
FROM ep2_payments py
JOIN ep2_orders o ON o.order_id = py.order_id
JOIN ep2_stores s ON s.store_id = o.store_id
WHERE py.paid_ts >= DATE '2026-10-17' - 30
GROUP BY s.region, py.method
ORDER BY monto_cobrado DESC;

SELECT /*+ gather_plan_statistics */ /* EFT_Q3_DESPUES */
       s.region, py.method,
       COUNT(*)       AS pagos,
       SUM(py.amount) AS monto_cobrado
FROM ep2_payments py
JOIN ep2_orders o ON o.order_id = py.order_id
JOIN ep2_stores s ON s.store_id = o.store_id
WHERE py.paid_ts >= DATE '2026-10-17' - 30
GROUP BY s.region, py.method
ORDER BY monto_cobrado DESC;


-- ------------------------------------------------------------
-- Parte 2: métricas DESPUÉS
-- ------------------------------------------------------------
SELECT REGEXP_SUBSTR(sql_text, 'EFT_(Q[0-9]R?)_DESPUES', 1, 1, NULL, 1) AS consulta,
       executions                                    AS ejecuciones,
       ROUND(buffer_gets / executions)               AS lecturas_logicas,
       ROUND(elapsed_time / executions / 1000, 1)    AS ms_promedio,
       plan_hash_value
FROM   v$sql
WHERE  parsing_schema_name = 'OWNER_JF'
AND    REGEXP_LIKE(sql_text, '/\* EFT_Q[0-9]R?_DESPUES \*/')
AND    sql_text NOT LIKE '%v$sql%'
AND    executions > 0
ORDER  BY consulta;

-- ------------------------------------------------------------
-- Parte 3: comparación ANTES vs DESPUÉS
-- Se compara la columna Buffers de la fila 0 (lecturas lógicas de la última
-- ejecución) de los planes reales del script 10 (ANTES) y de la Parte 4 de
-- este script (DESPUÉS), igual que en la EP2.
-- Nota (16-12-2026): la primera versión de este script incluía aquí una
-- consulta automática sobre V$SQL_PLAN_STATISTICS_ALL que no devolvió filas,
-- porque al crear los índices y recolectar estadísticas (script 11) Oracle
-- invalida los cursores anteriores y descarta sus estadísticas de ejecución.
-- Por eso se retiró y la comparación se hace con los planes capturados:
--   Q1  570  -> 460   (-19,3 %)
--   Q2  2425 -> 167   (-93,1 %)   índices
--   Q2R 2425 -> 145   (-94,0 %)   índices + reescritura
--   Q3  194  -> 82    (-57,7 %)
-- Evidencias: evidencias\eft\optimizacion\05-07 (ANTES) y 10-13 (DESPUÉS).
-- ------------------------------------------------------------

-- ------------------------------------------------------------
-- Parte 4: planes de ejecución reales DESPUÉS
-- ------------------------------------------------------------
SELECT t.plan_table_output AS plan_eft_q1_despues
FROM  (SELECT sql_id, child_number FROM v$sql
        WHERE sql_text LIKE '%/* EFT_Q1_DESPUES */%' AND sql_text NOT LIKE '%v$sql%'
        ORDER BY last_active_time DESC FETCH FIRST 1 ROW ONLY) s,
      TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;

SELECT t.plan_table_output AS plan_eft_q2_despues
FROM  (SELECT sql_id, child_number FROM v$sql
        WHERE sql_text LIKE '%/* EFT_Q2_DESPUES */%' AND sql_text NOT LIKE '%v$sql%'
        ORDER BY last_active_time DESC FETCH FIRST 1 ROW ONLY) s,
      TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;

SELECT t.plan_table_output AS plan_eft_q2r_despues
FROM  (SELECT sql_id, child_number FROM v$sql
        WHERE sql_text LIKE '%/* EFT_Q2R_DESPUES */%' AND sql_text NOT LIKE '%v$sql%'
        ORDER BY last_active_time DESC FETCH FIRST 1 ROW ONLY) s,
      TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;

SELECT t.plan_table_output AS plan_eft_q3_despues
FROM  (SELECT sql_id, child_number FROM v$sql
        WHERE sql_text LIKE '%/* EFT_Q3_DESPUES */%' AND sql_text NOT LIKE '%v$sql%'
        ORDER BY last_active_time DESC FETCH FIRST 1 ROW ONLY) s,
      TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;

-- ------------------------------------------------------------
-- Parte 5: equivalencia Q2 original vs reescrita (esperado: 0 y 0)
-- ------------------------------------------------------------
SELECT COUNT(*) AS original_menos_reescrita FROM (
  SELECT c.customer_id, c.full_name, c.city,
         (SELECT COUNT(*) FROM ep2_orders o WHERE o.customer_id = c.customer_id AND o.status = 'PAID') AS pedidos_pagados,
         (SELECT NVL(SUM(o.total_amount), 0) FROM ep2_orders o WHERE o.customer_id = c.customer_id AND o.status = 'PAID') AS monto_pagado
  FROM ep2_customers c WHERE c.segment = 'Mayorista'
  MINUS
  SELECT c.customer_id, c.full_name, c.city, COUNT(o.order_id), NVL(SUM(o.total_amount), 0)
  FROM ep2_customers c LEFT JOIN ep2_orders o ON o.customer_id = c.customer_id AND o.status = 'PAID'
  WHERE c.segment = 'Mayorista' GROUP BY c.customer_id, c.full_name, c.city);

SELECT COUNT(*) AS reescrita_menos_original FROM (
  SELECT c.customer_id, c.full_name, c.city, COUNT(o.order_id), NVL(SUM(o.total_amount), 0)
  FROM ep2_customers c LEFT JOIN ep2_orders o ON o.customer_id = c.customer_id AND o.status = 'PAID'
  WHERE c.segment = 'Mayorista' GROUP BY c.customer_id, c.full_name, c.city
  MINUS
  SELECT c.customer_id, c.full_name, c.city,
         (SELECT COUNT(*) FROM ep2_orders o WHERE o.customer_id = c.customer_id AND o.status = 'PAID'),
         (SELECT NVL(SUM(o.total_amount), 0) FROM ep2_orders o WHERE o.customer_id = c.customer_id AND o.status = 'PAID')
  FROM ep2_customers c WHERE c.segment = 'Mayorista');
