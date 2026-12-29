# IDY1103 · Administración de Bases de Datos — Proyecto Semestral "Salud Integral 360"

Proyecto semestral desarrollado por **Jennifer Albornoz** para la asignatura **IDY1103 Administración de Bases de Datos** de Duoc UC, segundo semestre 2026.

---

## ¿Qué es este proyecto?

Durante el semestre trabajamos sobre un **caso único**: la base de datos de **Salud Integral 360**, una red de clínicas que maneja datos de pacientes, atenciones, pedidos y pagos. El caso plantea tres problemas que una empresa real enfrenta con sus datos:

| Problema | Pregunta que responde |
|---|---|
| 🔐 **Seguridad** | ¿Quién puede ver o modificar cada dato? |
| ⚡ **Rendimiento** | ¿Por qué los reportes son lentos y cómo se aceleran? |
| 🛟 **Continuidad operativa** | ¿Qué pasa si el servidor falla o alguien borra datos? |

Cada evaluación parcial resolvió una parte del problema, y la **Evaluación Final Transversal (EFT)** integró todo en una solución completa en la nube.

```
EP1 Seguridad  ──►  EP2 Rendimiento  ──►  EP3 Continuidad  ──►  EFT Solución integrada
(Oracle + Mongo)    (Oracle 21c)         (MongoDB Atlas)        (Oracle Cloud OCI)
```

---

## Tecnologías utilizadas

| Área | Herramientas |
|---|---|
| Bases de datos relacionales | Oracle Database 21c (local) · Oracle Autonomous Database 26ai (OCI) |
| Bases de datos NoSQL | MongoDB Community Server 8 · MongoDB Atlas 8.0 · Replica set local de 3 nodos |
| Nube | Oracle Cloud Infrastructure (OCI Always Free) · Object Storage · MongoDB Atlas (M0) |
| Herramientas | SQL Developer · Database Actions · mongosh · MongoDB Compass · Database Tools (mongodump, mongorestore, mongoimport) |
| Automatización | Python 3 · PowerShell · Batch (CMD) · DBMS_SCHEDULER · Programador de tareas de Windows |
| Seguridad de respaldos | 7-Zip AES-256 · SHA-256 / MD5 · DPAPI · Data Pump |

---

## Evaluaciones del semestre

### 🔐 EP1 — Administración segura de accesos (Oracle + MongoDB)

Diseño del modelo de acceso en dos motores instalados localmente, aplicando **mínimo privilegio (PoLP)**.

- Creación de esquema, usuarios, roles y objetos en **Oracle 21c** y **MongoDB**.
- Perfiles diferenciados: administrador, lectura, lectura + escritura controlada y auditor.
- **Pruebas de acceso permitido y denegado** para cada usuario, con evidencia.
- Políticas de contraseñas (expiración, bloqueo, no reutilización), auditoría y bitácora de accesos.
- Respaldo inicial con `mongodump` y monitoreo básico.

📁 `scripts/ep1` · `evidencias/ep1` · `diagramas/ep1`

### ⚡ EP2 — Optimización de rendimiento (Oracle 21c)

Análisis y optimización de **tres consultas críticas** sobre un dataset de **142.020 filas** (sucursales, clientes, productos, pedidos, ítems y pagos).

- Línea base con planes de ejecución (`EXPLAIN PLAN`, `V$SQL`) antes de optimizar.
- Optimización paso a paso: estadísticas, índices y reescritura de consultas, midiendo cada cambio.
- Corrección de observaciones de la EP1 (auditoría de sesiones y cifrado de red AES-256).

| Consulta | Lecturas lógicas antes → después | Mejora |
|---|---|---|
| Q1 · Ingresos por producto | 534 → 432 | **−19 %** |
| Q2 · Clientes mayoristas con mayor monto pagado | 2.299 → 158 | **−93 %** |
| Q3 · Conciliación de cobros por región y medio de pago | 187 → 77 | **−59 %** |

También medimos el costo: con los índices, una carga masiva de 100.000 filas fue 5,5 veces más lenta. Los índices aceleran la lectura, pero encarecen la escritura.

📁 `scripts/ep2` · `evidencias/ep2` · `diagramas/ep2`

### 🛟 EP3 — Continuidad operativa y DRP (MongoDB Atlas)

Migración de la base de la EP2 a **MongoDB Atlas** y construcción de toda la estrategia de continuidad.

- **Migración Oracle → Atlas sin pérdida:** 142.020 filas = 142.020 documentos, sumas de dinero idénticas al centavo y las 3 consultas de la EP2 con los mismos resultados en ambos motores.
- **Modelo documental** con pedidos embebidos e índices (−85 % a −90 % de documentos examinados).
- **Seguridad:** 3 roles personalizados y 18/18 pruebas de permisos conformes; la auditora trabaja con una cuenta propia de solo lectura.
- **Respaldos:** completos e incrementales, cifrados con AES-256, verificados con SHA-256 y guardados con la **regla 3-2-1** (incluye una bóveda donde solo se puede agregar).
- **Restauración probada** en una base alterna: 169.040 documentos, 0 fallidos, 31/31 controles OK.
- **Alta disponibilidad:** replica set local de 3 nodos con keyFile y failover automático.
- **Respaldo automático** con tarea programada, reintentos y credenciales protegidas con DPAPI.
- **Simulación de desastre (DRP):** privilegio indebido, borrado de datos y caída del nodo primario, con auditoría, contención y recuperación.

| Métrica | Objetivo | Logrado |
|---|---|---|
| **RPO** (datos perdidos) | ≤ 10 min | **0**: 1.766/1.766 pedidos recuperados |
| **RTO** (tiempo de recuperación) | ≤ 10 min | **7,1 min** |

📁 `scripts/ep3` · `evidencias/ep3` · `diagramas/ep3`

### ☁️ EFT — Solución integrada en Oracle Cloud (OCI)

Integración del trabajo del semestre en **Oracle Autonomous Database 26ai** en la nube, con dos instancias en dominios de disponibilidad distintos: **producción** y un **ambiente alternativo de recuperación**.

- **Carga del caso:** limpieza de los CSV con Python y carga de **142.020 filas**, con 0 rechazadas.
- **Respaldo y restauración:** respaldo con Data Pump en un bucket privado de Object Storage (verificado con MD5) y restauración en la segunda base en **37,5 s**, con datos idénticos antes y después.
- **Optimización:** se repitieron en la nube las técnicas de la EP2.
- **Seguridad:** segundo factor (llave FIDO) en la consola, lista de acceso por IP, roles con mínimo privilegio, perfil de contraseñas y auditoría unificada; las acciones prohibidas fallan y quedan registradas.
- **Respaldo automático fuera de horario** con `DBMS_SCHEDULER` (diario a las 02:00).
- **Runbook** de operación y **bitácora** del proyecto.

| Consulta | Reducción de buffers |
|---|---|
| Q1 | **−19,3 %** |
| Q2 | **−93,1 %** (reescrita: −94,0 %) |
| Q3 | **−57,7 %** |

📁 `scripts/eft` · `evidencias/eft` · `diagramas/eft` · `datos_csv`

---

## Estructura del repositorio

```
IDY1103-administracion-bases-de-datos/
├── informes/        Informes técnicos de cada evaluación (EP1, EP2, EP3, EFT)
├── Presentacion/    Presentaciones de cada evaluación
├── extras/          Runbook EFT, manual EP2 y bitácora del proyecto
├── scripts/
│   ├── ep1/         Usuarios, roles, pruebas de acceso y seguridad (Oracle + MongoDB)
│   ├── ep2/         Dataset, consultas, planes de ejecución y optimizaciones
│   ├── ep3/         Migración, respaldos, restauración, replica set y DRP
│   └── eft/         Carga en OCI, Data Pump, optimización, seguridad y respaldo automático
├── evidencias/      Capturas de pantalla que respaldan cada resultado (ep1, ep2, ep3, eft)
├── diagramas/       Arquitectura, modelos de acceso, flujos DRP y comparaciones
└── datos_csv/       Datos del caso (142.020 filas) con su huella SHA-256
```

Cada carpeta de `scripts/` tiene su propio `README` con el **orden de ejecución**, el usuario o la conexión que corresponde a cada script y los resultados esperados.

---

## Cómo revisar el proyecto

1. **Visión general:** lee `informes/Informe_EFT_Equipo_JF.pdf`, que resume e integra el semestre completo.
2. **Detalle por etapa:** revisa los informes de EP1, EP2 y EP3 en `informes/`.
3. **Reproducir:** sigue el `README` de cada carpeta en `scripts/`.
4. **Comprobar:** cada resultado tiene su captura en `evidencias/`.

---

## Nota de seguridad

Este repositorio es una versión pública del trabajo académico:

- Las contraseñas de laboratorio de los scripts se reemplazaron por `password`. Los scripts de la EP3 y la EFT nunca guardaron contraseñas reales: las piden al ejecutarse.
- Los correos personales y las claves visibles en capturas e informes fueron tapados.
- No se incluyen credenciales, tokens de acceso ni el material entregado por el docente.

---

## Autora

**Jennifer Albornoz**

Duoc UC · IDY1103 Administración de Bases de Datos · 2026
