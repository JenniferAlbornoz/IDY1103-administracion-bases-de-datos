SCRIPTS EP1 - IDY1103 - Equipo JF
=================================

Copia sin cambios de los scripts entregados en la EP1 (12-09-2026).
Entorno de la EP1: Oracle Database 21c y MongoDB 8.x, ambos instalados en
local (laboratorio). Ese entorno no se usa en el EFT.

Contraseñas escritas en estos scripts
-------------------------------------
Los siguientes scripts contienen contraseñas en texto plano:

  01_oracle_creacion_usuarios_roles_objetos_EP1_EQUIPO_JF.sql
  02_oracle_pruebas_acceso_EP1_EQUIPO_JF.sql
  04_mongo_creacion_usuarios_roles_EP1_EQUIPO_JF.js
  05_mongo_pruebas_acceso_EP1_EQUIPO_JF.js
  06_mongo_seguridad_EP1_EQUIPO_JF.js

- Las de APP_ADMIN, APP_USER_1, APP_USER_2 y AUDITOR (password,
  password, password, password) son las credenciales que la pauta
  de la EP1 pedía usar (punto A.2: "Crea los siguientes usuarios ... con
  estas credenciales").
- La de OWNER_EP1_EQUIPO_JF (password) la definió el equipo para el
  usuario propietario, siguiendo el mismo patrón.
- Las de MongoDB siguen el mismo patrón de la pauta (password, etc.).
- HACKER_TEST / password es un usuario de prueba para demostrar que un
  usuario sin privilegios no puede crear usuarios (acceso denegado).

Eran contraseñas de laboratorio, en una instancia local que ya no existe.
Los scripts se conservan tal como se entregaron para que coincidan con la
evidencia de la EP1.

Mejora aplicada desde entonces
------------------------------
- EP2: se corrigieron la auditoría de sesiones (AUDIT SESSION) y el cifrado
  de red AES256 de la EP1.
- EP3: ningún script guarda contraseñas; las piden las herramientas al
  ejecutarse (passwordPrompt, Read-Host, mongodump/mongorestore) y se
  guardan en un gestor de contraseñas.
- EFT: los scripts usan el texto ESCRIBE_AQUI_LA_CONTRASEÑA, que se
  reemplaza al ejecutar y nunca se guarda con la contraseña real.

=====================================================================
 DETALLE DE CADA SCRIPT
 (explicaciones que antes estaban en el encabezado de cada archivo)
=====================================================================

01_oracle_creacion_usuarios_roles_objetos_EP1_EQUIPO_JF.sql
  Qué hace: Esquema, usuarios, roles, objetos y datos en Oracle.

02_oracle_pruebas_acceso_EP1_EQUIPO_JF.sql
  Qué hace: Pruebas de acceso permitido y denegado (A.7).
  Cómo ejecutar: cada bloque requiere una conexión distinta en
  SQL Developer (una conexión por usuario), ya que Oracle no
  permite cambiar de usuario dentro de la misma sesión como sí
  ocurre en MongoDB con db.auth().
  Todas las conexiones usan: localhost:1521, Service Name = sys

03_oracle_seguridad_EP1_EQUIPO_JF.sql
  Qué hace: Políticas de seguridad y buenas prácticas en Oracle (ítem C).
  Ítem C) Políticas de seguridad y buenas prácticas - Oracle

04_mongo_creacion_usuarios_roles_EP1_EQUIPO_JF.js
  Qué hace: Base, colecciones, datos, usuarios y roles en MongoDB.

05_mongo_pruebas_acceso_EP1_EQUIPO_JF.js
  Qué hace: Pruebas de acceso permitido y denegado en MongoDB (B.3).
  Cómo ejecutar: cada bloque se conecta con un usuario distinto.
  Se puede usar "mongosh -u <usuario> -p '<clave>'
  --authenticationDatabase db_ep1_equipo_jf" desde una terminal
  nueva por cada usuario, o "db.auth(usuario, clave)" dentro de
  una misma sesión ya conectada como admin.

06_mongo_seguridad_EP1_EQUIPO_JF.js
  Qué hace: Políticas de seguridad y buenas prácticas en MongoDB (ítem C).
  Ítem C) Políticas de seguridad y buenas prácticas - MongoDB
