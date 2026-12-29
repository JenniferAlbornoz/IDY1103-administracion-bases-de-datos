-- ============================================================
-- EP2 · IDY1103 · Equipo JF · Script 03: optimizaciones, un paso a la vez
-- Conexión: OWNER_JF · Cada PASO con F5 y medir con el script 05
-- Detalle: README_scripts_EP2_EQUIPO_JF.txt
-- ============================================================

-- ------------------------------------------------------------
-- PASO 0: estado inicial (solo mirar; confirma que solo hay índices PK)
-- ------------------------------------------------------------
SELECT index_name, table_name FROM user_indexes
WHERE table_name LIKE 'EP2%' ORDER BY table_name, index_name;

-- ------------------------------------------------------------
-- PASO 1 (Q1, Q2, Q3): recolectar estadísticas del optimizador
-- Medir: 05 -> bloques Q1, Q2 y Q3
-- ------------------------------------------------------------
BEGIN
  DBMS_STATS.GATHER_SCHEMA_STATS(ownname => USER, cascade => TRUE);
END;
/

-- ------------------------------------------------------------
-- PASO 2 (Q1): índice sobre el filtro de ep2_orders
-- Cubre order_ts y status (filtro) y order_id (para el JOIN)
-- Medir: 05 -> bloque Q1
-- ------------------------------------------------------------
CREATE INDEX idx_ep2_ord_ts_status ON ep2_orders (order_ts, status, order_id);

-- ------------------------------------------------------------
-- PASO 3 (Q1): índice sobre la clave de JOIN de ep2_order_items
-- Incluye las columnas que la consulta usa (cubre la consulta)
-- Medir: 05 -> bloque Q1
-- ------------------------------------------------------------
CREATE INDEX idx_ep2_oi_order ON ep2_order_items (order_id, product_id, qty, unit_price);

-- ------------------------------------------------------------
-- PASO 4 (Q2): índice para las subconsultas de pedidos pagados
-- Cubre customer_id, status y total_amount
-- Medir: 05 -> bloque Q2 (original)
-- ------------------------------------------------------------
CREATE INDEX idx_ep2_ord_cust_status ON ep2_orders (customer_id, status, total_amount);

-- ------------------------------------------------------------
-- PASO 5 (Q2): reescritura de la consulta (LEFT JOIN + GROUP BY)
-- No crea nada: se mide la consulta reescrita
-- Medir: 05 -> bloque Q2 (reescrita)
-- ------------------------------------------------------------

-- ------------------------------------------------------------
-- PASO 6 (Q2): AJUSTE QUE NO DEBERÍA AYUDAR
-- segment tiene pocos valores distintos (Mayorista ~33 % de los clientes):
-- filtro poco selectivo, el optimizador probablemente no use el índice
-- Medir: 05 -> bloque Q2 (reescrita) y comparar con el paso 5
-- ------------------------------------------------------------
CREATE INDEX idx_ep2_cus_segment ON ep2_customers (segment);

-- ------------------------------------------------------------
-- PASO 7 (Q3): índice sobre el filtro de fecha de pagos
-- Cubre paid_ts (filtro) y order_id, method, amount (lo que usa la consulta)
-- Medir: 05 -> bloque Q3
-- ------------------------------------------------------------
CREATE INDEX idx_ep2_pay_paid ON ep2_payments (paid_ts, order_id, method, amount);

-- ------------------------------------------------------------
-- PASO 8 (Q3): índice para resolver el JOIN con ep2_orders
-- Cubre order_id y store_id
-- Medir: 05 -> bloque Q3
-- ------------------------------------------------------------
CREATE INDEX idx_ep2_ord_order_store ON ep2_orders (order_id, store_id);

-- ------------------------------------------------------------
-- PASO 9: tamaño de los índices creados (costo en espacio)
-- ------------------------------------------------------------
SELECT segment_name AS indice, ROUND(bytes/1024) AS kb
FROM user_segments
WHERE segment_type = 'INDEX' AND segment_name LIKE 'IDX_EP2%'
ORDER BY segment_name;

-- ------------------------------------------------------------
-- PASO 10: costo en escrituras (INSERT con y sin índices)
-- Se usa una copia vacía de ep2_orders para no tocar los datos reales.
-- Anotar el tiempo "Tarea terminada en X segundos" de cada bloque.
-- ------------------------------------------------------------
CREATE TABLE ep2_orders_copy AS SELECT * FROM ep2_orders WHERE 1 = 0;

-- 10a) INSERT sin índices (100.000 filas)
BEGIN
  FOR i IN 1..5 LOOP
    INSERT INTO ep2_orders_copy SELECT * FROM ep2_orders;
  END LOOP;
  COMMIT;
END;
/

-- 10b) crear los mismos 3 índices de ep2_orders sobre la copia y repetir
TRUNCATE TABLE ep2_orders_copy;
CREATE INDEX idx_ep2_c1 ON ep2_orders_copy (order_ts, status, order_id);
CREATE INDEX idx_ep2_c2 ON ep2_orders_copy (customer_id, status, total_amount);
CREATE INDEX idx_ep2_c3 ON ep2_orders_copy (order_id, store_id);

BEGIN
  FOR i IN 1..5 LOOP
    INSERT INTO ep2_orders_copy SELECT * FROM ep2_orders;
  END LOOP;
  COMMIT;
END;
/

-- 10c) limpiar la copia de prueba
DROP TABLE ep2_orders_copy PURGE;

-- ------------------------------------------------------------
-- REVERTIR (solo si hay que repetir las mediciones desde el ANTES)
-- Elimina los índices creados; deja las estadísticas.
-- ------------------------------------------------------------
-- DROP INDEX idx_ep2_ord_ts_status;
-- DROP INDEX idx_ep2_oi_order;
-- DROP INDEX idx_ep2_ord_cust_status;
-- DROP INDEX idx_ep2_cus_segment;
-- DROP INDEX idx_ep2_pay_paid;
-- DROP INDEX idx_ep2_ord_order_store;
