-- ============================================================
-- EFT · IDY1103 · Equipo JF · Script 11: optimización, estadísticas e índices de la EP2
-- Base: SALUD360PROD · Conexión: OWNER_JF (después del script 10) · Ejecutar con F5
-- Detalle: README_scripts_EFT_EQUIPO_JF.txt
-- ============================================================

-- Estadísticas del optimizador
BEGIN
  DBMS_STATS.GATHER_SCHEMA_STATS(ownname => USER, cascade => TRUE);
END;
/

-- Q1: filtro de fecha y estado en pedidos + JOIN con ítems
CREATE INDEX idx_ep2_ord_ts_status   ON ep2_orders      (order_ts, status, order_id);
CREATE INDEX idx_ep2_oi_order        ON ep2_order_items (order_id, product_id, qty, unit_price);

-- Q2: subconsultas de pedidos pagados por cliente
CREATE INDEX idx_ep2_ord_cust_status ON ep2_orders      (customer_id, status, total_amount);

-- Q3: filtro de fecha de pago + JOIN con pedidos
CREATE INDEX idx_ep2_pay_paid        ON ep2_payments    (paid_ts, order_id, method, amount);
CREATE INDEX idx_ep2_ord_order_store ON ep2_orders      (order_id, store_id);

-- Verificación: índices creados y su tamaño (costo en espacio)
SELECT i.table_name, i.index_name, ROUND(s.bytes / 1024) AS kb
FROM   user_indexes i
JOIN   user_segments s ON s.segment_name = i.index_name
WHERE  i.index_name LIKE 'IDX\_EP2%' ESCAPE '\'
ORDER  BY i.table_name, i.index_name;
