/* =====================================================================
   SUITE EA2 - Origen (jardineria_BK.sqlite) y Staging (staging_BK.sqlite)
   Se ejecuta sobre las copias de respaldo que entrego EA2. El origen es
   'main' y el staging queda adjunto como 'stg'.
   Mismo formato que 10_pruebas_origen_ea3.sql.
   ===================================================================== */

/* ---------------- Origen EA2: anomalias documentadas (Tabla 2 del informe) ---------------- */
-- @test E2-O-01 | Integridad referencial | hallazgo 1: pedidos asociados a un cliente inexistente (cliente 38) | DETECCION | 5
SELECT COUNT(*) FROM pedido p LEFT JOIN cliente c ON c.ID_cliente = p.ID_cliente WHERE c.ID_cliente IS NULL;
-- @detalle E2-O-01
SELECT p.ID_pedido, p.ID_cliente, p.estado, p.fecha_pedido FROM pedido p LEFT JOIN cliente c ON c.ID_cliente = p.ID_cliente WHERE c.ID_cliente IS NULL;
-- @test E2-O-02 | Integridad referencial | hallazgo 2: lineas de detalle de pedidos que no existen (ids 116 a 128) | DETECCION | 21
SELECT COUNT(*) FROM detalle_pedido d LEFT JOIN pedido p ON p.ID_pedido = d.ID_pedido WHERE p.ID_pedido IS NULL;
-- @test E2-O-03 | Integridad referencial | hallazgo 3: lineas de pedidos que pertenecen al cliente inexistente 38 | DETECCION | 12
SELECT COUNT(*) FROM detalle_pedido d JOIN pedido p ON p.ID_pedido = d.ID_pedido LEFT JOIN cliente c ON c.ID_cliente = p.ID_cliente WHERE c.ID_cliente IS NULL;
-- @test E2-O-04 | Integridad referencial | hallazgo 4: pagos de un cliente inexistente | DETECCION | 1
SELECT COUNT(*) FROM pago p LEFT JOIN cliente c ON c.ID_cliente = p.ID_cliente WHERE c.ID_cliente IS NULL;
-- @test E2-O-05 | Unicidad | hallazgo 5: cliente duplicado (Lasas S.A., ids 5 y 11) | DETECCION | 1
SELECT COUNT(*) FROM cliente c WHERE EXISTS (SELECT 1 FROM cliente d WHERE d.ID_cliente < c.ID_cliente AND d.nombre_cliente = c.nombre_cliente AND d.telefono = c.telefono);
-- @test E2-O-06 | Consistencia | hallazgo 6: pedidos de clientes validos con estado y fechas incoherentes | DETECCION | 21
SELECT COUNT(*) FROM pedido p WHERE p.ID_cliente IN (SELECT ID_cliente FROM cliente)
  AND ((estado = 'Entregado' AND (fecha_entrega IS NULL OR fecha_entrega < fecha_pedido))
    OR (estado <> 'Entregado' AND fecha_entrega IS NOT NULL) OR fecha_esperada < fecha_pedido);
-- @test E2-O-07 | Validez | hallazgo 7 (corregido en el script): producto.Categoria numerica y existente en las 276 filas | CONTROL | 0
SELECT COUNT(*) FROM producto p LEFT JOIN Categoria_producto c ON c.Id_Categoria = p.Categoria WHERE typeof(p.Categoria) <> 'integer' OR c.Id_Categoria IS NULL;
-- @test E2-O-08 | Integridad referencial | detalle -> producto, cliente -> empleado, empleado -> oficina sin huerfanos | CONTROL | 0
SELECT (SELECT COUNT(*) FROM detalle_pedido d LEFT JOIN producto p ON p.ID_producto = d.ID_producto WHERE p.ID_producto IS NULL)
     + (SELECT COUNT(*) FROM cliente c LEFT JOIN empleado e ON e.ID_empleado = c.ID_empleado_rep_ventas WHERE c.ID_empleado_rep_ventas IS NOT NULL AND e.ID_empleado IS NULL)
     + (SELECT COUNT(*) FROM empleado e LEFT JOIN oficina o ON o.ID_oficina = e.ID_oficina WHERE o.ID_oficina IS NULL);
-- @test E2-O-09 | Validez | estado de pedido fuera del dominio | CONTROL | 0
SELECT COUNT(*) FROM pedido WHERE estado NOT IN ('Entregado', 'Pendiente', 'Rechazado');
-- @test E2-O-10 | Validez | cantidad <= 0, precio_unidad <= 0 o total de pago <= 0 | CONTROL | 0
SELECT (SELECT COUNT(*) FROM detalle_pedido WHERE cantidad <= 0 OR precio_unidad <= 0) + (SELECT COUNT(*) FROM pago WHERE total <= 0);
-- @test E2-O-11 | Unicidad | HALLAZGO numero_linea repetido dentro de un pedido en el origen de EA2 (grupos pedido+linea) | HALLAZGO | 3
SELECT COUNT(*) FROM (SELECT ID_pedido, numero_linea FROM detalle_pedido GROUP BY ID_pedido, numero_linea HAVING COUNT(*) > 1);
-- @detalle E2-O-11
SELECT ID_pedido, numero_linea, COUNT(*) AS filas, group_concat(ID_producto) AS productos FROM detalle_pedido GROUP BY ID_pedido, numero_linea HAVING COUNT(*) > 1;

/* ---------------- Staging EA2: reconciliacion origen = cargados + rechazados (Tabla 5) ---------------- */
-- @test E2-S-01 | Conciliacion | oficina: origen - cargados - rechazados | CONTROL | 0
SELECT (SELECT COUNT(*) FROM oficina) - (SELECT COUNT(*) FROM stg.stg_oficina) - (SELECT COUNT(*) FROM stg.stg_rechazados WHERE tabla_origen = 'oficina');
-- @test E2-S-02 | Conciliacion | empleado: origen - cargados - rechazados | CONTROL | 0
SELECT (SELECT COUNT(*) FROM empleado) - (SELECT COUNT(*) FROM stg.stg_empleado) - (SELECT COUNT(*) FROM stg.stg_rechazados WHERE tabla_origen = 'empleado');
-- @test E2-S-03 | Conciliacion | Categoria_producto: origen - cargados - rechazados | CONTROL | 0
SELECT (SELECT COUNT(*) FROM Categoria_producto) - (SELECT COUNT(*) FROM stg.stg_categoria) - (SELECT COUNT(*) FROM stg.stg_rechazados WHERE tabla_origen = 'Categoria_producto');
-- @test E2-S-04 | Conciliacion | cliente: 36 - 35 cargados - 1 rechazado | CONTROL | 0
SELECT (SELECT COUNT(*) FROM cliente) - (SELECT COUNT(*) FROM stg.stg_cliente) - (SELECT COUNT(*) FROM stg.stg_rechazados WHERE tabla_origen = 'cliente');
-- @test E2-S-05 | Conciliacion | producto: origen - cargados - rechazados | CONTROL | 0
SELECT (SELECT COUNT(*) FROM producto) - (SELECT COUNT(*) FROM stg.stg_producto) - (SELECT COUNT(*) FROM stg.stg_rechazados WHERE tabla_origen = 'producto');
-- @test E2-S-06 | Conciliacion | pedido: 115 - 110 cargados - 5 rechazados | CONTROL | 0
SELECT (SELECT COUNT(*) FROM pedido) - (SELECT COUNT(*) FROM stg.stg_pedido) - (SELECT COUNT(*) FROM stg.stg_rechazados WHERE tabla_origen = 'pedido');
-- @test E2-S-07 | Conciliacion | detalle_pedido: 318 - 285 cargados - 33 rechazados | CONTROL | 0
SELECT (SELECT COUNT(*) FROM detalle_pedido) - (SELECT COUNT(*) FROM stg.stg_detalle_pedido) - (SELECT COUNT(*) FROM stg.stg_rechazados WHERE tabla_origen = 'detalle_pedido');
-- @test E2-S-08 | Conciliacion | pago: 26 - 25 cargados - 1 rechazado | CONTROL | 0
SELECT (SELECT COUNT(*) FROM pago) - (SELECT COUNT(*) FROM stg.stg_pago) - (SELECT COUNT(*) FROM stg.stg_rechazados WHERE tabla_origen = 'pago');
-- @test E2-S-09 | Conciliacion | ventas de pedidos validos: origen = staging = 206.523 (diferencia) | CONTROL | 0
SELECT ABS((SELECT SUM(d.cantidad * d.precio_unidad) FROM detalle_pedido d JOIN pedido p ON p.ID_pedido = d.ID_pedido JOIN cliente c ON c.ID_cliente = p.ID_cliente)
         - (SELECT SUM(total_linea) FROM stg.stg_detalle_pedido));
-- @test E2-S-10 | Conciliacion | total de ventas en staging = 206.523 | CONTROL | 206523
SELECT SUM(total_linea) FROM stg.stg_detalle_pedido;
-- @test E2-S-11 | Conciliacion | total de pagos validos en staging = 196.769 | CONTROL | 196769
SELECT SUM(total) FROM stg.stg_pago;
-- @test E2-S-12 | Conciliacion | pagos validos: origen = staging (diferencia) | CONTROL | 0
SELECT ABS((SELECT SUM(p.total) FROM pago p JOIN cliente c ON c.ID_cliente = p.ID_cliente) - (SELECT SUM(total) FROM stg.stg_pago));

/* ---------------- Staging EA2: integridad referencial (los seis controles) ---------------- */
-- @test E2-S-13 | Integridad referencial | stg_pedido sin cliente | CONTROL | 0
SELECT COUNT(*) FROM stg.stg_pedido p LEFT JOIN stg.stg_cliente c ON c.id_cliente = p.id_cliente WHERE c.id_cliente IS NULL;
-- @test E2-S-14 | Integridad referencial | stg_detalle_pedido sin pedido | CONTROL | 0
SELECT COUNT(*) FROM stg.stg_detalle_pedido d LEFT JOIN stg.stg_pedido p ON p.id_pedido = d.id_pedido WHERE p.id_pedido IS NULL;
-- @test E2-S-15 | Integridad referencial | stg_detalle_pedido sin producto | CONTROL | 0
SELECT COUNT(*) FROM stg.stg_detalle_pedido d LEFT JOIN stg.stg_producto p ON p.id_producto = d.id_producto WHERE p.id_producto IS NULL;
-- @test E2-S-16 | Integridad referencial | stg_pago sin cliente | CONTROL | 0
SELECT COUNT(*) FROM stg.stg_pago p LEFT JOIN stg.stg_cliente c ON c.id_cliente = p.id_cliente WHERE c.id_cliente IS NULL;
-- @test E2-S-17 | Integridad referencial | stg_producto sin categoria | CONTROL | 0
SELECT COUNT(*) FROM stg.stg_producto p LEFT JOIN stg.stg_categoria c ON c.id_categoria = p.id_categoria WHERE c.id_categoria IS NULL;
-- @test E2-S-18 | Integridad referencial | stg_empleado sin oficina | CONTROL | 0
SELECT COUNT(*) FROM stg.stg_empleado e LEFT JOIN stg.stg_oficina o ON o.id_oficina = e.id_oficina WHERE o.id_oficina IS NULL;

/* ---------------- Staging EA2: rechazos y alertas (Tabla 6) ---------------- */
-- @test E2-S-19 | Trazabilidad | stg_rechazados tiene 40 filas (1 + 12 + 21 + 1 + 5) | CONTROL | 40
SELECT COUNT(*) FROM stg.stg_rechazados;
-- @test E2-S-20 | Trazabilidad | rechazos por motivo coinciden con la Tabla 6 (cliente 1, detalle 12 + 21, pago 1, pedido 5) | CONTROL | 0
SELECT ABS((SELECT COUNT(*) FROM stg.stg_rechazados WHERE tabla_origen='cliente') - 1)
     + ABS((SELECT COUNT(*) FROM stg.stg_rechazados WHERE tabla_origen='detalle_pedido' AND motivo LIKE '%cliente inexistente%') - 12)
     + ABS((SELECT COUNT(*) FROM stg.stg_rechazados WHERE tabla_origen='detalle_pedido' AND motivo LIKE '%no existe en la tabla pedido%') - 21)
     + ABS((SELECT COUNT(*) FROM stg.stg_rechazados WHERE tabla_origen='pago') - 1)
     + ABS((SELECT COUNT(*) FROM stg.stg_rechazados WHERE tabla_origen='pedido') - 5);
-- @test E2-S-21 | Trazabilidad | claves repetidas en stg_rechazados (mismo registro rechazado dos veces por el mismo motivo) | CONTROL | 0
SELECT COUNT(*) FROM (SELECT tabla_origen, clave_origen, motivo FROM stg.stg_rechazados GROUP BY 1, 2, 3 HAVING COUNT(*) > 1);
-- @test E2-S-22 | Trazabilidad | registros rechazados que aun aparecen cargados en staging (cliente 11, pedidos de cliente 38, pago 38) | CONTROL | 0
SELECT (SELECT COUNT(*) FROM stg.stg_cliente WHERE id_cliente = 11)
     + (SELECT COUNT(*) FROM stg.stg_pedido WHERE id_cliente = 38)
     + (SELECT COUNT(*) FROM stg.stg_pago WHERE id_cliente = 38);
-- @test E2-S-23 | Consistencia | pedidos cargados con alerta_calidad (Tabla 6: 9 + 5 + 3 + 3 + 1) | CONTROL | 21
SELECT COUNT(*) FROM stg.stg_pedido WHERE alerta_calidad IS NOT NULL;
-- @test E2-S-24 | Consistencia | pedidos cargados sin alerta (Tabla 6) | CONTROL | 89
SELECT COUNT(*) FROM stg.stg_pedido WHERE alerta_calidad IS NULL;
-- @test E2-S-25 | Consistencia | pedido con fechas incoherentes SIN alerta_calidad (ninguno debe escaparse) | CONTROL | 0
SELECT COUNT(*) FROM stg.stg_pedido WHERE alerta_calidad IS NULL
  AND ((estado = 'Entregado' AND (fecha_entrega IS NULL OR fecha_entrega < fecha_pedido)) OR (estado <> 'Entregado' AND fecha_entrega IS NOT NULL) OR fecha_esperada < fecha_pedido);
-- @test E2-S-26 | Consistencia | pedido con alerta_calidad pero sin incoherencia real (falsos positivos) | CONTROL | 0
SELECT COUNT(*) FROM stg.stg_pedido WHERE alerta_calidad IS NOT NULL
  AND NOT ((estado = 'Entregado' AND (fecha_entrega IS NULL OR fecha_entrega < fecha_pedido)) OR (estado <> 'Entregado' AND fecha_entrega IS NOT NULL) OR fecha_esperada < fecha_pedido);

/* ---------------- Staging EA2: exactitud, unicidad y completitud ---------------- */
-- @test E2-S-27 | Exactitud | total_linea <> cantidad x precio_unidad | CONTROL | 0
SELECT COUNT(*) FROM stg.stg_detalle_pedido WHERE total_linea <> cantidad * precio_unidad;
-- @test E2-S-28 | Exactitud | margen_unitario <> precio_venta - precio_proveedor | CONTROL | 0
SELECT COUNT(*) FROM stg.stg_producto WHERE margen_unitario IS NOT (precio_venta - precio_proveedor);
-- @test E2-S-29 | Unicidad | clientes duplicados en stg_cliente | CONTROL | 0
SELECT COUNT(*) FROM (SELECT nombre_cliente FROM stg.stg_cliente GROUP BY nombre_cliente HAVING COUNT(*) > 1);
-- @test E2-S-30 | Completitud | fecha_carga nula en cualquier tabla stg_* | CONTROL | 0
SELECT (SELECT COUNT(*) FROM stg.stg_oficina WHERE fecha_carga IS NULL) + (SELECT COUNT(*) FROM stg.stg_empleado WHERE fecha_carga IS NULL)
     + (SELECT COUNT(*) FROM stg.stg_categoria WHERE fecha_carga IS NULL) + (SELECT COUNT(*) FROM stg.stg_cliente WHERE fecha_carga IS NULL)
     + (SELECT COUNT(*) FROM stg.stg_producto WHERE fecha_carga IS NULL) + (SELECT COUNT(*) FROM stg.stg_pedido WHERE fecha_carga IS NULL)
     + (SELECT COUNT(*) FROM stg.stg_detalle_pedido WHERE fecha_carga IS NULL) + (SELECT COUNT(*) FROM stg.stg_pago WHERE fecha_carga IS NULL);
-- @test E2-S-31 | Validez | cantidad o precio no positivos en stg_detalle_pedido | CONTROL | 0
SELECT COUNT(*) FROM stg.stg_detalle_pedido WHERE cantidad <= 0 OR precio_unidad <= 0;
-- @test E2-S-32 | Validez | estado fuera del dominio en stg_pedido | CONTROL | 0
SELECT COUNT(*) FROM stg.stg_pedido WHERE estado NOT IN ('Entregado', 'Pendiente', 'Rechazado');
-- @test E2-S-33 | Unicidad | HALLAZGO numero_linea repetido dentro de un pedido en stg_detalle_pedido (no detectado por EA2) | CONTROL | 0
SELECT COUNT(*) FROM (SELECT id_pedido, numero_linea FROM stg.stg_detalle_pedido GROUP BY id_pedido, numero_linea HAVING COUNT(*) > 1);
