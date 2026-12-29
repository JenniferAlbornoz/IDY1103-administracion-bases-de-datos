# ============================================================
# EFT · IDY1103 · Equipo JF · Script 01: limpieza de los CSV de la EP3 para cargarlos en Oracle
# Uso: python scripts\eft\01_limpieza_csv_EFT_EQUIPO_JF.py C:\ep3_export datos_csv
# Detalle: README_scripts_EFT_EQUIPO_JF.txt
# ============================================================
import csv
import re
import sys
from pathlib import Path

TABLAS = ["ep2_stores", "ep2_customers", "ep2_products",
          "ep2_orders", "ep2_order_items", "ep2_payments"]

origen = Path(sys.argv[1] if len(sys.argv) > 1 else r"C:\ep3_export")
destino = Path(sys.argv[2] if len(sys.argv) > 2 else "datos_csv")
destino.mkdir(exist_ok=True)

total = 0
for tabla in TABLAS:
    with open(origen / f"{tabla}.csv", encoding="utf-8", newline="") as fi, \
         open(destino / f"{tabla}.csv", "w", encoding="utf-8", newline="") as fo:
        lector = csv.reader(fi)
        escritor = csv.writer(fo, lineterminator="\r\n")

        # 1) Encabezados: los CSV de la EP3 traen el tipo de MongoDB pegado
        #    al nombre (store_id.int32(), price.decimal()). Oracle no acepta
        #    esos nombres, así que se deja solo el nombre de la columna.
        encabezado = next(lector)
        escritor.writerow([re.sub(r"\..*$", "", c) for c in encabezado])

        # Columnas que necesitan conversión
        col_booleanas = [i for i, c in enumerate(encabezado) if c.endswith(".boolean()")]
        col_fechas = [i for i, c in enumerate(encabezado) if ".date_go(" in c]

        filas = 0
        for fila in lector:
            # 2) is_active: en la EP3 se exportó como true/false para MongoDB;
            #    en Oracle la columna es NUMBER(1), por eso vuelve a 1/0.
            for i in col_booleanas:
                fila[i] = "1" if fila[i] == "true" else "0"
            # 3) Fechas: 2026-08-31T03:41:12 -> 2026-08-31 03:41:12
            #    (formato que la carga de datos de Oracle reconoce directo).
            for i in col_fechas:
                fila[i] = fila[i].replace("T", " ")
            escritor.writerow(fila)
            filas += 1

    total += filas
    print(f"{tabla}: {filas} filas")

# Control: la EP2 y la EP3 tienen 142.020 filas en total
print(f"TOTAL: {total} filas", "[OK]" if total == 142020 else "[REVISAR]")
