# Informe de pruebas de calidad de datos — Proyecto Jardinería

**Autora:** Valeria Molina Caro · **Asignatura:** Bases de Datos II · **Docente:** Carolina Marquez Narvaez
**Universidad Digital de Antioquia**

## 1. Objetivo y alcance

Determinar la calidad de los datos en las tres etapas del proyecto y verificar que las anomalías detectadas quedaron corregidas:

| Etapa | Qué se prueba | Fuente de los datos |
|---|---|---|
| EA1 – Modelo estrella | Que el modelo propuesto carga sin huérfanos y reproduce las cifras del informe (Tablas 9 y 10) | Origen de EA3 cargado en SQLite |
| EA2 – Staging | Origen con anomalías, reconciliación origen = cargados + rechazados, integridad, alertas | Respaldos SQLite entregados en EA2 (`02_EA2_Staging/respaldos`) |
| EA3 – ETL y data mart | Origen, capas `stg_*` y `trf_*`, dimensiones y hechos | Reconstrucción en SQLite del ETL de EA3 (816 INSERT del script de origen) |

Se ejecutan **237 pruebas** con una sola orden (`python3 ejecutar_pruebas_calidad.py`). Resultado: **0 fallas**.

## 2. Método

**Dimensiones de calidad evaluadas:** completitud, unicidad, validez (dominios y rangos), consistencia (entre campos y en el tiempo), integridad referencial, exactitud de las medidas, razonabilidad (valores atípicos), conciliación entre capas, aditividad y trazabilidad.

**Cuatro tipos de prueba.** Cada una es una consulta SQL que devuelve un solo número, comparado con el valor esperado:

| Tipo | Significado | Pruebas |
|---|---|---:|
| `CONTROL` | Regla que debe cumplirse (casi siempre 0 violaciones) | 198 |
| `DETECCION` | Anomalía ya documentada en EA2/EA3; la prueba la *redescubre* de forma independiente y el conteo debe coincidir | 21 |
| `HALLAZGO` | Anomalía **nueva**, no registrada en ninguna evidencia anterior | 2 |
| `OBSERVACION` | Característica del dato que no se corrige (decisión de negocio); se fija su conteo para detectar cambios | 16 |

**Antes y después.** Cada prueba se ejecuta dos veces: sobre el dato tal como se entregó y sobre una copia con las correcciones de `correcciones/` aplicadas. Un `CONTROL` que falla antes y pasa después se reporta como `CORREGIDO`.

**Contraste con SQL Server.** El ETL de EA3 se ejecutó originalmente en SQL Server (los `.bak` y los CSV de `03_EA3_ETL_DataMart/resultados`). Como aquí no hay SQL Server, el ETL se tradujo a SQLite (`sql/01_etl_staging_sqlite.sql`, `sql/02_etl_datamart_sqlite.sql`) y se comprobó que produce **lo mismo que SQL Server**: 32 pruebas "EVIDENCIAS_EA3" comparan `etl_log.csv`, `validaciones.csv`, `dq_incidencias.csv` (conteos e identificadores) y las consultas Q01, Q03, Q05, Q06, Q08, Q11 y Q15 contra lo recalculado. Todas coinciden.

## 3. Batería de pruebas

| Suite | Archivo | Pruebas | Qué cubre |
|---|---|---:|---|
| EA1_MODELO_ESTRELLA | `sql/13_pruebas_modelo_ea1.sql` | 16 | Volumen del modelo, integridad, medidas y las respuestas de las Tablas 9 y 10 (Thymus Vulgaris 961, Ornamentales 154, 2008 con 118.558) |
| EA2_ORIGEN_STAGING | `sql/20_pruebas_ea2_origen_staging.sql` | 44 | Los 6 hallazgos de la Tabla 2 de EA2, reconciliación de las 8 tablas, 6 controles de integridad, rechazos y alertas |
| EA3_ORIGEN | `sql/10_pruebas_origen_ea3.sql` | 57 | Perfilado del origen: las 13 reglas DQ01–DQ13, integridad, unicidad, completitud, validez, razonabilidad |
| EA3_STAGING | `sql/11_pruebas_staging_ea3.sql` | 31 | Extracción fiel, conciliación, y que cada anomalía del origen quedó corregida en `trf_*` |
| EA3_DATAMART | `sql/12_pruebas_datamart_ea3.sql` | 57 | Volumen, FK, unicidad, medidas, aditividad, fechas, `dim_tiempo`, dimensiones |
| EVIDENCIAS_EA3 | `ejecutar_pruebas_calidad.py` | 32 | Contraste con los CSV generados por SQL Server |

Resultados completos: `resultados/resultados_pruebas.csv` (una fila por prueba), `resultados/detalle_anomalias.csv` (70 registros concretos afectados), `resultados/resumen_por_dimension.csv` e `resultados/INFORME_resultados.md`.

## 4. Resultados

| Estado | Pruebas |
|---|---:|
| OK (el dato cumple la regla) | 194 |
| CORREGIDO (fallaba y pasa tras la corrección) | 4 |
| DETECTADO (anomalía documentada, redescubierta) | 21 |
| HALLAZGO CONFIRMADO (anomalía nueva) | 2 |
| OBSERVADO (no se corrige) | 16 |
| **FALLA** | **0** |

### 4.1 Anomalías documentadas que las pruebas redescubren

Las 13 reglas de `dq_incidencias.csv` de EA3 (211 incidencias) se recalculan con consultas propias sobre el origen y coinciden en número; en las reglas por registro (DQ03–DQ06 y DQ12) coinciden también los identificadores exactos.

| Regla | Anomalía | Casos | Prueba | Control posterior (debe ser 0) |
|---|---|---:|---|---|
| DQ01 | Cliente duplicado (ids 5 y 11) | 1 | ORI-UN-05 | STG-DQ-01, STG-DQ-02, DM-UN-04 |
| DQ02 | Línea de detalle duplicada exacta (pedido 101) | 1 | ORI-UN-06 | STG-DQ-03, DM-UN-01 |
| DQ03 | Pedido entregado sin fecha de entrega | 3 | ORI-CS-01 | STG-DQ-05, DM-FE-03 |
| DQ04 | Fecha esperada anterior al pedido | 4 | ORI-CS-02 | STG-DQ-05, DM-FE-03 |
| DQ05 | Entrega anterior al pedido | 2 | ORI-CS-03 | STG-DQ-04, DM-FE-01 |
| DQ06 | Fecha de entrega en pedido no entregado | 16 | ORI-CS-04 | STG-DQ-04, DM-FE-02 |
| DQ07 | Caracteres corruptos de codificación | 3 | ORI-VA-12 | STG-DQ-07, DM-DI-05 |
| DQ08 | País con varios nombres (Spain, EEUU…) | 37 | ORI-VA-11 | STG-DQ-09, DM-DI-04 |
| DQ09 | Región inconsistente o vacía | 12 | ORI-CS-08 | STG-DQ-10, DM-DI-02 |
| DQ10 | Espacios sobrantes | 47 | ORI-CS-06 | STG-DQ-11 |
| DQ11 | Cadenas vacías en lugar de NULL | 65 | ORI-CS-07 | STG-DQ-11, STG-DQ-12 |
| DQ12 | Precio unitario < 50 % del precio de lista | 5 | ORI-RZ-01 | STG-DQ-13, DM-ME-11, DM-ME-12 |
| DQ13 | Carácter de escape sobrante en nombres | 15 | ORI-VA-13 | STG-DQ-08, DM-DI-05 |

En EA2 las pruebas E2-O-01 a E2-O-06 reproducen los seis hallazgos de su Tabla 2 (5 pedidos del cliente 38, 21 líneas de pedidos inexistentes, 12 líneas en cascada, 1 pago huérfano, 1 cliente duplicado, 21 pedidos con fechas incoherentes). La reconciliación (origen = cargados + rechazados) da diferencia 0 en las 8 tablas, y los totales monetarios (206.523 ventas; 196.769 pagos) coinciden entre origen y staging.

### 4.2 Hallazgo nuevo: `numero_linea` repetido dentro de un pedido

Ninguna evidencia anterior lo detectó.

- **Qué pasa.** En el origen de EA3, 14 pedidos tienen `numero_linea` repetido o con huecos (15 pares pedido-línea repetidos). Los pedidos 9 y 48 repiten números, el 11 salta de la línea 1 a la 3, y 19 líneas del producto 87 (Cerezo, 10 × 70; detalles 300 a 318) traen todas `numero_linea = 1` aunque varios de esos pedidos ya tenían una línea 1. El origen de EA2 tiene el mismo problema en 3 pares pedido-línea.
- **Dónde llegó.** Pasó sin alerta por `trf_detalle` y `fact_ventas` (EA3) y por `stg_detalle_pedido` (EA2). La clave natural (pedido, línea) deja de ser única.
- **Impacto.** No altera importes ni conteos, porque `id_detalle_pedido` sí es único, pero rompe cualquier consulta que use la línea como identificador y la dimensión degenerada del hecho.
- **Corrección.** Renumerar 1..n por pedido conservando el orden relativo (`correcciones/01_corregir_numero_linea_*.sql`). Con la corrección aplicada pasan a 0: DM-UN-06, DM-UN-07, STG-DQ-17 y E2-S-33, y todos los totales siguen idénticos.
- **Alcance de la corrección.** Está probada en SQLite. La versión para SQL Server (`01_corregir_numero_linea_sqlserver.sql`) tiene la misma lógica pero no se pudo ejecutar aquí; hay que probarla en SSMS antes de aplicarla. No se modificó ningún script original de EA2 ni EA3.

### 4.3 Observaciones que no se corrigen (requieren decisión de negocio)

| Prueba | Observación | Casos | Recomendación |
|---|---|---:|---|
| DM-NE-01 | 7 de los 18 clientes que pagan han pagado más que sus ventas efectivas (p. ej. Tendo Garden: pagó 81.849, ventas efectivas 3.100). La tabla `pago` no referencia pedidos | 7 | Confirmar con negocio si faltan pedidos o si son anticipos; mientras tanto, no usar `fact_pagos − fact_ventas` como cartera |
| ORI-RZ-02 / DM-DI-10 | Productos con costo 0 (todas las Aromáticas): el margen aparece como 100 % | 10 | Obtener el costo real; excluir de análisis de margen |
| ORI-CS-09 / DM-DI-09 | Región con granularidad mezclada: macro-regiones (EMEA, APAC), códigos de estado (CA, MA), un distrito (Chiyoda-Ku), y 5 clientes `Sin región` | 22 | Definir una jerarquía país → región o agregar un atributo `macro_region` |
| ORI-CO-07 | Pedidos sin ninguna línea de detalle (no entran en `fact_ventas`) | 13 | Confirmar si son pedidos vacíos o líneas perdidas |
| DM-FE-04 | Pedidos entregados sin fecha de entrega válida (sk −1) | 11 | Completar la fecha en el sistema origen |
| ORI-RZ-04 | Líneas vendidas por encima del precio de lista | 16 | Aceptable si hay recargos; documentar |
| ORI-RZ-05 | Entregas con más de 30 días de retraso | 3 | Revisar manualmente |
| ORI-RZ-06 | Nombres de producto repetidos con códigos distintos (el producto se identifica por código) | 41 | Ya tratado: el modelo usa `codigo_producto` |
| ORI-VA-14 | Herramientas con código numérico (11679, 21636, 22225, 30310) fuera del formato `LL-nnn` | 4 | Aceptable; documentar |
| ORI-CO-08 / ORI-CO-09 | Categoría Herbáceas sin productos; 17 clientes sin pedidos | 1 / 17 | Informativo |
| DM-RI-08 | Miembros de dimensión sin hechos (129 productos, 16 clientes, 20 empleados) | 165 | Informativo |
| DM-DI-11 | Nombre de cliente en minúscula (`france telecom`) | 1 | Normalizar capitalización en una próxima versión |
| ORI-CS-05 | Cliente duplicado (id 11): no tiene pedidos ni pagos; el único pago de Lasas S.A. está en el id 5 | 1 | Sin acción |

## 5. ¿Detectan de verdad los problemas? Prueba de sensibilidad

Para descartar pruebas que siempre pasan, se inyectaron 7 defectos en el data mart reconstruido: una FK huérfana, una fila de hechos duplicada, una medida alterada, un país no estandarizado, un día de semana mal calculado en `dim_tiempo`, un pedido sin cliente en el origen y una cantidad negativa. **Se dispararon 19 pruebas `CONTROL`** que cubren esos defectos (ORI-RI-01, ORI-VA-01, DM-RI-02, DM-RI-07, DM-UN-01, DM-ME-01, DM-ME-02, DM-DI-04, DM-TI-03, entre otras). Esa comprobación se hizo una vez y no forma parte del repositorio.

## 6. Alcance de las pruebas

- **Ejecución.** Las pruebas se ejecutan en SQLite para que cualquiera pueda correrlas sin instalar un servidor. El ETL de EA3 se tradujo a SQLite y sus resultados se contrastaron con los generados en SQL Server (32 comparaciones contra `etl_log`, `validaciones`, `dq_incidencias` y las consultas analíticas), y todos coinciden.
- **Versiones del origen.** Cada evidencia trabajó con su propia versión del script de Jardinería: la de EA2 incluye registros huérfanos que Staging rechaza, y la de EA3 ya viene sin ellos. Cada suite de pruebas se ejecuta contra la versión que le corresponde.
- **Evolución del criterio de ventas.** EA1 responde sus tres preguntas con las 318 líneas del origen. EA3 afina el criterio al excluir los pedidos rechazados y la línea duplicada, por lo que sus cifras son más precisas. Las pruebas verifican ambas versiones.
- **Qué no verifican.** Las pruebas validan reglas y coherencia entre tablas. No pueden confirmar si un valor aparentemente válido corresponde a una venta real.

## 7. Cómo reproducir

```bash
cd 04_Pruebas_Calidad_Datos
python3 ejecutar_pruebas_calidad.py      # requiere Python 3 y SQLite >= 3.44; no instala nada
```

Escribe los resultados en `resultados/` y devuelve código 1 si alguna prueba falla. `python3 construir_bd_pruebas.py` deja la base reconstruida (`jardineria_pruebas.sqlite`) para consultarla a mano.
