# Resultados de la corrida de pruebas de calidad de datos

Generado por `ejecutar_pruebas_calidad.py` el 2026-11-29. Pruebas ejecutadas: **237** | Fallas: **0**.

## Resumen por suite

| Suite | Pruebas | OK | CORREGIDO | DETECTADO | HALLAZGO CONFIRMADO | OBSERVADO | FALLA |
|---|---:|---:|---:|---:|---:|---:|---:|
| EA1_MODELO_ESTRELLA | 16 | 16 | 0 | 0 | 0 | 0 | 0 |
| EA2_ORIGEN_STAGING | 44 | 36 | 1 | 6 | 1 | 0 | 0 |
| EA3_DATAMART | 57 | 49 | 2 | 0 | 0 | 6 | 0 |
| EA3_ORIGEN | 57 | 31 | 0 | 15 | 1 | 10 | 0 |
| EA3_STAGING | 31 | 30 | 1 | 0 | 0 | 0 | 0 |
| EVIDENCIAS_EA3 | 32 | 32 | 0 | 0 | 0 | 0 | 0 |
| **Total** | **237** | **194** | **4** | **21** | **2** | **16** | **0** |

## Pruebas que cambiaron de estado tras aplicar las correcciones

| Prueba | Descripcion | Antes | Despues | Esperado |
|---|---|---:|---:|---:|
| E2-S-33 | HALLAZGO numero_linea repetido dentro de un pedido en stg_detalle_pedido (no detectado por EA2) | 3 | 0 | 0 |
| STG-DQ-17 | HALLAZGO numero_linea repetido dentro de un pedido en trf_detalle (grupos pedido+linea repetidos) | 15 | 0 | 0 |
| DM-UN-06 | HALLAZGO numero_linea repetido dentro de un pedido en fact_ventas (grupos pedido+linea repetidos) | 15 | 0 | 0 |
| DM-UN-07 | HALLAZGO numero_linea no consecutivo (1..n) dentro del pedido en fact_ventas (pedidos afectados) | 14 | 0 | 0 |

## Hallazgos nuevos (no registrados en EA1-EA3)

| Prueba | Descripcion | Casos |
|---|---|---:|
| E2-O-11 | HALLAZGO numero_linea repetido dentro de un pedido en el origen de EA2 (grupos pedido+linea) | 3 |
| ORI-UN-08 | HALLAZGO numero_linea repetido o con huecos dentro de un mismo pedido (pedidos afectados) | 14 |

## Observaciones (caracteristicas del dato que no se corrigen)

| Prueba | Descripcion | Casos |
|---|---|---:|
| ORI-CO-07 | pedido sin ninguna linea de detalle | 13 |
| ORI-CO-08 | categoria sin productos (Herbaceas) | 1 |
| ORI-CO-09 | cliente que nunca ha hecho un pedido | 17 |
| ORI-VA-14 | codigo de producto sin formato LL-nnn (herramientas con codigo numerico) | 4 |
| ORI-CS-05 | pagos registrados a nombre del cliente duplicado (ids 5 y 11; ninguno en el 11) | 1 |
| ORI-CS-09 | region con granularidad mezclada en oficina (oficinas con EMEA/APAC, codigo de estado o distrito en region) | 6 |
| ORI-RZ-02 | producto con precio_proveedor = 0 (costo desconocido: margen 100% artificial) | 10 |
| ORI-RZ-04 | linea vendida por encima del precio de lista | 16 |
| ORI-RZ-05 | entrega con mas de 30 dias de retraso sobre lo esperado | 3 |
| ORI-RZ-06 | nombre de producto repetido con codigos distintos (se identifica por codigo) | 41 |
| DM-RI-08 | miembros de dimension sin ningun hecho: 129 productos + 16 clientes (sin ventas ni pagos) + 20 empleados sin ventas | 165 |
| DM-FE-04 | pedidos entregados sin fecha de entrega valida (miembro -1) | 11 |
| DM-DI-09 | region con granularidad mezclada (EMEA, APAC, codigos de estado, distritos) (17 empleados en 6 oficinas + 5 clientes 'Sin región') | 22 |
| DM-DI-10 | productos con costo 0 (margen 100% artificial) en dim_producto | 10 |
| DM-DI-11 | nombre de cliente que empieza en minuscula (inconsistencia de formato) | 1 |
| DM-NE-01 | clientes cuyos pagos superan sus ventas efectivas (7 de 18 pagadores; el pago no referencia un pedido) | 7 |

El detalle de cada prueba esta en `resultados_pruebas.csv` y los registros afectados en `detalle_anomalias.csv`.
