-- ============================================================
-- EFT · IDY1103 · Equipo JF · Script 10: optimización, medición ANTES de Q1, Q2 y Q3
-- Base: SALUD360PROD · Conexión: OWNER_JF (requiere el script 09) · Ejecutar con F5
-- Detalle: README_scripts_EFT_EQUIPO_JF.txt
-- ============================================================

-- ------------------------------------------------------------
-- Parte 0: estado inicial (índices y estadísticas)
-- ------------------------------------------------------------
SELECT table_name, index_name
FROM   user_indexes
WHERE  table_name LIKE 'EP2\_%' ESCAPE '\'
ORDER  BY table_name, index_name;

SELECT table_name, num_rows, TO_CHAR(last_analyzed, 'YYYY-MM-DD HH24:MI') AS estadisticas
FROM   user_tables
WHERE  table_name LIKE 'EP2\_%' ESCAPE '\'
ORDER  BY table_name;

-- ------------------------------------------------------------
-- Parte 1: ejecución de las consultas (2 veces cada una)
-- ------------------------------------------------------------
-- Q1 - Top 10 productos por ingresos (30 días, sin cancelados)
SELECT /*+ gather_plan_statistics */ /* EFT_Q1_ANTES */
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

SELECT /*+ gather_plan_statistics */ /* EFT_Q1_ANTES */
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

-- Q2 - Top 20 clientes mayoristas por monto pagado (subconsultas correlacionadas)
SELECT /*+ gather_plan_statistics */ /* EFT_Q2_ANTES */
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

SELECT /*+ gather_plan_statistics */ /* EFT_Q2_ANTES */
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

-- Q3 - Conciliación de cobros por región y medio de pago (30 días)
SELECT /*+ gather_plan_statistics */ /* EFT_Q3_ANTES */
       s.region, py.method,
       COUNT(*)       AS pagos,
       SUM(py.amount) AS monto_cobrado
FROM ep2_payments py
JOIN ep2_orders o ON o.order_id = py.order_id
JOIN ep2_stores s ON s.store_id = o.store_id
WHERE py.paid_ts >= DATE '2026-10-17' - 30
GROUP BY s.region, py.method
ORDER BY monto_cobrado DESC;

SELECT /*+ gather_plan_statistics */ /* EFT_Q3_ANTES */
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
-- Parte 2: métricas ANTES (lecturas lógicas por ejecución = métrica de la EP2)
-- ------------------------------------------------------------
SELECT REGEXP_SUBSTR(sql_text, 'EFT_(Q[0-9]R?)_ANTES', 1, 1, NULL, 1) AS consulta,
       executions                                    AS ejecuciones,
       ROUND(buffer_gets / executions)               AS lecturas_logicas,
       ROUND(elapsed_time / executions / 1000, 1)    AS ms_promedio,
       plan_hash_value
FROM   v$sql
WHERE  parsing_schema_name = 'OWNER_JF'
AND    REGEXP_LIKE(sql_text, '/\* EFT_Q[0-9]R?_ANTES \*/')
AND    sql_text NOT LIKE '%v$sql%'
AND    executions > 0
ORDER  BY consulta;

-- ------------------------------------------------------------
-- Parte 3: planes de ejecución reales ANTES (columnas A-Rows y Buffers)
-- ------------------------------------------------------------
SELECT t.plan_table_output AS plan_eft_q1_antes
FROM  (SELECT sql_id, child_number FROM v$sql
        WHERE sql_text LIKE '%/* EFT_Q1_ANTES */%' AND sql_text NOT LIKE '%v$sql%'
        ORDER BY last_active_time DESC FETCH FIRST 1 ROW ONLY) s,
      TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;

SELECT t.plan_table_output AS plan_eft_q2_antes
FROM  (SELECT sql_id, child_number FROM v$sql
        WHERE sql_text LIKE '%/* EFT_Q2_ANTES */%' AND sql_text NOT LIKE '%v$sql%'
        ORDER BY last_active_time DESC FETCH FIRST 1 ROW ONLY) s,
      TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;

SELECT t.plan_table_output AS plan_eft_q3_antes
FROM  (SELECT sql_id, child_number FROM v$sql
        WHERE sql_text LIKE '%/* EFT_Q3_ANTES */%' AND sql_text NOT LIKE '%v$sql%'
        ORDER BY last_active_time DESC FETCH FIRST 1 ROW ONLY) s,
      TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;
