DATOS DEL CASO - EFT IDY1103 - Equipo JF
========================================

Origen: dataset de la EP2 (Oracle 21c), exportado a CSV con el script 01 de la EP3
        (carpeta C:\ep3_export, 21-11-2026). Los archivos originales no se modificaron.

Limpieza para Oracle: scripts\01_limpieza_csv_EFT_EQUIPO_JF.py (14-12-2026)
  1) Encabezados sin el tipo de MongoDB (store_id.int32() -> store_id).
  2) is_active de true/false a 1/0 (en Oracle es NUMBER(1)).
  3) Fechas de 2026-08-31T03:41:12 a 2026-08-31 03:41:12.
  El contenido de los datos no se cambia.

Formato: UTF-8, separador coma, primera fila con los nombres de columna.

Archivo                   Filas   SHA-256
ep2_stores.csv               20   05fcd29b317d5f1e46a8b000e83c1cf7e8b926ba157b0c27d69bbf7c3fa9e8eb
ep2_customers.csv          5000   b54122c22529c2b96a887f0ba3ce0e199924f9b7ef47879e2cb209baf91b33d5
ep2_products.csv           2000   019c0aa72c6520dc82abb7f7f6c51a786b475661e58a4a7343a62152d91cbd7f
ep2_orders.csv            20000   08e6ef3a9a6277ed970c115f9cc1631b9170ff24ae9d413d24a85cd075fb984b
ep2_order_items.csv      100000   7735cf1dc6d03536998738701436445027c5f0ca6c179908a86dd20a87f86d57
ep2_payments.csv          15000   8ba2d28765214d493581fa982adc90051f7317432325f70189c8c1fcdfc5928e
TOTAL                    142020

Para comprobar un archivo en Windows (PowerShell):
  Get-FileHash .\ep2_orders.csv -Algorithm SHA256
