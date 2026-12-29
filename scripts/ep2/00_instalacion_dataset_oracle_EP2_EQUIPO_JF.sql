-- ============================================================
-- EP2 · IDY1103 · Equipo JF · Script 00: instalación del dataset (sección Oracle)
-- Oracle 21c · Cada parte indica su conexión
-- Detalle: README_scripts_EP2_EQUIPO_JF.txt
-- ============================================================

-- ------------------------------------------------------------
-- PARTE 1 - Ejecutar como SYS (conexión SYS de SQL Developer)
-- Permisos mínimos de lectura sobre las vistas de rendimiento,
-- necesarios para que OWNER pueda ver el plan con estadísticas
-- reales (DBMS_XPLAN.DISPLAY_CURSOR). No se otorga DBA ni rol.
-- ------------------------------------------------------------
ALTER SESSION SET CONTAINER = SYS;

GRANT SELECT ON SYS.V_$SESSION TO OWNER_EP1_EQUIPO_JF;
GRANT SELECT ON SYS.V_$SQL TO OWNER_EP1_EQUIPO_JF;
GRANT SELECT ON SYS.V_$SQL_PLAN TO OWNER_EP1_EQUIPO_JF;
GRANT SELECT ON SYS.V_$SQL_PLAN_STATISTICS_ALL TO OWNER_EP1_EQUIPO_JF;


-- ------------------------------------------------------------
-- PARTE 2 - Ejecutar como OWNER_EP1_EQUIPO_JF (conexión OWNER_JF)
-- Usar "Ejecutar script" (F5), no "Ejecutar sentencia" (F9).
-- ------------------------------------------------------------

-- === LIMPIEZA (no falla si las tablas no existen) ===
BEGIN EXECUTE IMMEDIATE 'DROP TABLE ep2_payments'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE ep2_order_items'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE ep2_orders'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE ep2_products'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE ep2_customers'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE ep2_stores'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- === ESQUEMA (Oracle) ===
CREATE TABLE ep2_customers (
  customer_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  full_name   VARCHAR2(120) NOT NULL,
  email       VARCHAR2(160) NOT NULL,
  created_at  DATE DEFAULT SYSDATE NOT NULL,
  city        VARCHAR2(60) NOT NULL,
  segment     VARCHAR2(30) NOT NULL
);

CREATE TABLE ep2_products (
  product_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  product_name VARCHAR2(120) NOT NULL,
  category     VARCHAR2(40) NOT NULL,
  price        NUMBER(10,2) NOT NULL,
  is_active    NUMBER(1) DEFAULT 1 NOT NULL
);

CREATE TABLE ep2_stores (
  store_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  store_name VARCHAR2(80) NOT NULL,
  region     VARCHAR2(40) NOT NULL
);

CREATE TABLE ep2_orders (
  order_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  customer_id NUMBER NOT NULL,
  store_id    NUMBER NOT NULL,
  order_ts    DATE NOT NULL,
  status      VARCHAR2(20) NOT NULL,
  total_amount NUMBER(12,2) DEFAULT 0 NOT NULL,
  CONSTRAINT fk_orders_customer FOREIGN KEY (customer_id) REFERENCES ep2_customers(customer_id),
  CONSTRAINT fk_orders_store    FOREIGN KEY (store_id) REFERENCES ep2_stores(store_id)
);

CREATE TABLE ep2_order_items (
  item_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id   NUMBER NOT NULL,
  product_id NUMBER NOT NULL,
  qty        NUMBER NOT NULL,
  unit_price NUMBER(10,2) NOT NULL,
  CONSTRAINT fk_items_order   FOREIGN KEY (order_id) REFERENCES ep2_orders(order_id),
  CONSTRAINT fk_items_product FOREIGN KEY (product_id) REFERENCES ep2_products(product_id)
);

CREATE TABLE ep2_payments (
  payment_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id NUMBER NOT NULL,
  paid_ts  DATE NOT NULL,
  method   VARCHAR2(20) NOT NULL,
  amount   NUMBER(12,2) NOT NULL,
  CONSTRAINT fk_payments_order FOREIGN KEY (order_id) REFERENCES ep2_orders(order_id)
);

-- === CARGA DE DATOS (Oracle) ===

-- Stores (20)
INSERT INTO ep2_stores(store_name, region)
SELECT 'Sucursal ' || LEVEL,
       CASE TRUNC(DBMS_RANDOM.VALUE(1,5))
         WHEN 1 THEN 'RM'
         WHEN 2 THEN 'Maule'
         WHEN 3 THEN 'Biobío'
         ELSE 'Valparaíso'
       END
FROM dual
CONNECT BY LEVEL <= 20;

-- Customers (5000)
INSERT INTO ep2_customers(full_name, email, created_at, city, segment)
SELECT
  'Cliente ' || LEVEL,
  'cliente' || LEVEL || '@mail.cl',
  SYSDATE - TRUNC(DBMS_RANDOM.VALUE(0,365)),
  CASE TRUNC(DBMS_RANDOM.VALUE(1,6))
    WHEN 1 THEN 'Santiago'
    WHEN 2 THEN 'Talca'
    WHEN 3 THEN 'Curicó'
    WHEN 4 THEN 'Concepción'
    ELSE 'Valparaíso'
  END,
  CASE TRUNC(DBMS_RANDOM.VALUE(1,4))
    WHEN 1 THEN 'Retail'
    WHEN 2 THEN 'Mayorista'
    ELSE 'Online'
  END
FROM dual
CONNECT BY LEVEL <= 5000;

-- Products (2000)
INSERT INTO ep2_products(product_name, category, price, is_active)
SELECT
  'Producto ' || LEVEL,
  CASE TRUNC(DBMS_RANDOM.VALUE(1,6))
    WHEN 1 THEN 'Fertilizante'
    WHEN 2 THEN 'Riego'
    WHEN 3 THEN 'Herramienta'
    WHEN 4 THEN 'Semilla'
    ELSE 'Protección'
  END,
  ROUND(DBMS_RANDOM.VALUE(500, 50500), 2),
  CASE WHEN DBMS_RANDOM.VALUE(0,1) > 0.05 THEN 1 ELSE 0 END
FROM dual
CONNECT BY LEVEL <= 2000;

-- Orders (20000)
INSERT INTO ep2_orders(customer_id, store_id, order_ts, status, total_amount)
SELECT
  TRUNC(DBMS_RANDOM.VALUE(1,5001)),
  TRUNC(DBMS_RANDOM.VALUE(1,21)),
  SYSDATE - TRUNC(DBMS_RANDOM.VALUE(0,180)),
  CASE TRUNC(DBMS_RANDOM.VALUE(1,5))
    WHEN 1 THEN 'CREATED'
    WHEN 2 THEN 'PAID'
    WHEN 3 THEN 'SHIPPED'
    ELSE 'CANCELLED'
  END,
  0
FROM dual
CONNECT BY LEVEL <= 20000;

-- Order Items (100000)
INSERT INTO ep2_order_items(order_id, product_id, qty, unit_price)
SELECT
  TRUNC(DBMS_RANDOM.VALUE(1,20001)),
  TRUNC(DBMS_RANDOM.VALUE(1,2001)),
  TRUNC(DBMS_RANDOM.VALUE(1,6)),
  ROUND(DBMS_RANDOM.VALUE(500, 50500), 2)
FROM dual
CONNECT BY LEVEL <= 100000;

-- Payments (15000)
INSERT INTO ep2_payments(order_id, paid_ts, method, amount)
SELECT
  TRUNC(DBMS_RANDOM.VALUE(1,20001)),
  SYSDATE - TRUNC(DBMS_RANDOM.VALUE(0,180)),
  CASE TRUNC(DBMS_RANDOM.VALUE(1,4))
    WHEN 1 THEN 'CARD'
    WHEN 2 THEN 'TRANSFER'
    ELSE 'CASH'
  END,
  ROUND(DBMS_RANDOM.VALUE(1000, 201000), 2)
FROM dual
CONNECT BY LEVEL <= 15000;

COMMIT;

-- Actualiza total_amount
MERGE INTO ep2_orders o
USING (
  SELECT order_id, ROUND(SUM(qty*unit_price), 2) AS sum_total
  FROM ep2_order_items
  GROUP BY order_id
) s
ON (o.order_id = s.order_id)
WHEN MATCHED THEN UPDATE SET o.total_amount = s.sum_total;

COMMIT;

-- ------------------------------------------------------------
-- VERIFICACIÓN 1 (evidencia obligatoria): conteos de carga
-- Esperado: ~5.000 / ~20.000 / ~100.000
-- ------------------------------------------------------------
SELECT 'ep2_customers' AS tabla, COUNT(*) AS filas FROM ep2_customers
UNION ALL
SELECT 'ep2_orders', COUNT(*) FROM ep2_orders
UNION ALL
SELECT 'ep2_order_items', COUNT(*) FROM ep2_order_items;

-- ------------------------------------------------------------
-- VERIFICACIÓN 2: estado inicial de índices (solo claves primarias;
-- las claves foráneas y columnas de filtro NO tienen índice)
-- ------------------------------------------------------------
SELECT table_name, index_name
FROM user_indexes
WHERE table_name LIKE 'EP2%'
ORDER BY table_name;

-- ------------------------------------------------------------
-- VERIFICACIÓN 3: estado inicial de estadísticas del optimizador
-- (num_rows vacío = sin estadísticas recolectadas todavía)
-- ------------------------------------------------------------
SELECT table_name, num_rows, last_analyzed
FROM user_tables
WHERE table_name LIKE 'EP2%'
ORDER BY table_name;
