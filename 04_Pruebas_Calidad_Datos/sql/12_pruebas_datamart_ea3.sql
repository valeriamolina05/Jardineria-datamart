/* =====================================================================
   SUITE DATA MART (EA3) - modelo estrella: dim_* y fact_*
   Mismo formato que 10_pruebas_origen_ea3.sql. Todos los CONTROL deben dar
   el valor esperado; los que fallan antes de aplicar correcciones/ y pasan
   despues quedan reportados como CORREGIDO.
   ===================================================================== */

/* ---------------- Volumen: filas por tabla ---------------- */
-- @test DM-VO-01 | Conciliacion | dim_cliente = clientes canonicos (36 - 1 duplicado) | CONTROL | 35
SELECT COUNT(*) FROM dim_cliente;
-- @test DM-VO-02 | Conciliacion | dim_producto = 276 productos | CONTROL | 276
SELECT COUNT(*) FROM dim_producto;
-- @test DM-VO-03 | Conciliacion | dim_empleado = 31 empleados | CONTROL | 31
SELECT COUNT(*) FROM dim_empleado;
-- @test DM-VO-04 | Conciliacion | dim_estado_pedido = 3 estados | CONTROL | 3
SELECT COUNT(*) FROM dim_estado_pedido;
-- @test DM-VO-05 | Conciliacion | dim_tiempo = 1.461 dias (2006-2009) + miembro -1 | CONTROL | 1462
SELECT COUNT(*) FROM dim_tiempo;
-- @test DM-VO-06 | Conciliacion | fact_ventas = lineas de pedido sin duplicado (318 - 1) | CONTROL | 317
SELECT COUNT(*) FROM fact_ventas;
-- @test DM-VO-07 | Conciliacion | fact_pagos = 26 pagos del origen | CONTROL | 26
SELECT COUNT(*) FROM fact_pagos;
-- @test DM-VO-08 | Conciliacion | pedidos distintos en fact_ventas = pedidos con detalle en el origen (115 - 13) | CONTROL | 102
SELECT COUNT(DISTINCT id_pedido) FROM fact_ventas;

/* ---------------- Integridad referencial de los hechos ---------------- */
-- @test DM-RI-01 | Integridad referencial | fact_ventas sin dim_tiempo (pedido o entrega) | CONTROL | 0
SELECT COUNT(*) FROM fact_ventas f LEFT JOIN dim_tiempo t1 ON t1.sk_tiempo = f.sk_tiempo_pedido LEFT JOIN dim_tiempo t2 ON t2.sk_tiempo = f.sk_tiempo_entrega
WHERE t1.sk_tiempo IS NULL OR t2.sk_tiempo IS NULL;
-- @test DM-RI-02 | Integridad referencial | fact_ventas sin dim_cliente | CONTROL | 0
SELECT COUNT(*) FROM fact_ventas f LEFT JOIN dim_cliente d ON d.sk_cliente = f.sk_cliente WHERE d.sk_cliente IS NULL;
-- @test DM-RI-03 | Integridad referencial | fact_ventas sin dim_producto | CONTROL | 0
SELECT COUNT(*) FROM fact_ventas f LEFT JOIN dim_producto d ON d.sk_producto = f.sk_producto WHERE d.sk_producto IS NULL;
-- @test DM-RI-04 | Integridad referencial | fact_ventas sin dim_empleado | CONTROL | 0
SELECT COUNT(*) FROM fact_ventas f LEFT JOIN dim_empleado d ON d.sk_empleado = f.sk_empleado WHERE d.sk_empleado IS NULL;
-- @test DM-RI-05 | Integridad referencial | fact_ventas sin dim_estado_pedido | CONTROL | 0
SELECT COUNT(*) FROM fact_ventas f LEFT JOIN dim_estado_pedido d ON d.sk_estado_pedido = f.sk_estado_pedido WHERE d.sk_estado_pedido IS NULL;
-- @test DM-RI-06 | Integridad referencial | fact_pagos sin dim_tiempo o sin dim_cliente | CONTROL | 0
SELECT COUNT(*) FROM fact_pagos f LEFT JOIN dim_tiempo t ON t.sk_tiempo = f.sk_tiempo_pago LEFT JOIN dim_cliente c ON c.sk_cliente = f.sk_cliente
WHERE t.sk_tiempo IS NULL OR c.sk_cliente IS NULL;
-- @test DM-RI-07 | Integridad referencial | PRAGMA foreign_key_check (todas las FK declaradas) | CONTROL | 0
SELECT COUNT(*) FROM pragma_foreign_key_check;
-- @test DM-RI-08 | Integridad referencial | miembros de dimension sin ningun hecho: 129 productos + 16 clientes (sin ventas ni pagos) + 20 empleados sin ventas | OBSERVACION | 165
SELECT (SELECT COUNT(*) FROM dim_producto p WHERE NOT EXISTS (SELECT 1 FROM fact_ventas f WHERE f.sk_producto = p.sk_producto))
     + (SELECT COUNT(*) FROM dim_cliente c WHERE NOT EXISTS (SELECT 1 FROM fact_ventas f WHERE f.sk_cliente = c.sk_cliente)
                                             AND NOT EXISTS (SELECT 1 FROM fact_pagos f WHERE f.sk_cliente = c.sk_cliente))
     + (SELECT COUNT(*) FROM dim_empleado e WHERE NOT EXISTS (SELECT 1 FROM fact_ventas f WHERE f.sk_empleado = e.sk_empleado));

/* ---------------- Unicidad ---------------- */
-- @test DM-UN-01 | Unicidad | id_detalle_pedido repetido en fact_ventas (una fila por linea) | CONTROL | 0
SELECT COUNT(*) FROM (SELECT id_detalle_pedido FROM fact_ventas GROUP BY id_detalle_pedido HAVING COUNT(*) > 1);
-- @test DM-UN-02 | Unicidad | id_pago_origen repetido en fact_pagos | CONTROL | 0
SELECT COUNT(*) FROM (SELECT id_pago_origen FROM fact_pagos GROUP BY id_pago_origen HAVING COUNT(*) > 1);
-- @test DM-UN-03 | Unicidad | claves de negocio repetidas en dim_cliente, dim_producto o dim_empleado | CONTROL | 0
SELECT (SELECT COUNT(*) FROM (SELECT id_cliente_origen FROM dim_cliente GROUP BY 1 HAVING COUNT(*) > 1))
     + (SELECT COUNT(*) FROM (SELECT id_producto_origen FROM dim_producto GROUP BY 1 HAVING COUNT(*) > 1))
     + (SELECT COUNT(*) FROM (SELECT id_empleado_origen FROM dim_empleado GROUP BY 1 HAVING COUNT(*) > 1));
-- @test DM-UN-04 | Unicidad | clientes duplicados en dim_cliente (nombre + telefono + ciudad) | CONTROL | 0
SELECT COUNT(*) FROM (SELECT UPPER(nombre_cliente), telefono, UPPER(ciudad) FROM dim_cliente GROUP BY 1, 2, 3 HAVING COUNT(*) > 1);
-- @test DM-UN-05 | Unicidad | codigo_producto repetido en dim_producto | CONTROL | 0
SELECT COUNT(*) FROM (SELECT codigo_producto FROM dim_producto GROUP BY codigo_producto HAVING COUNT(*) > 1);
-- @test DM-UN-06 | Unicidad | HALLAZGO numero_linea repetido dentro de un pedido en fact_ventas (grupos pedido+linea repetidos) | CONTROL | 0
SELECT COUNT(*) FROM (SELECT id_pedido, numero_linea FROM fact_ventas GROUP BY id_pedido, numero_linea HAVING COUNT(*) > 1);
-- @detalle DM-UN-06
SELECT id_pedido, numero_linea, COUNT(*) AS filas, group_concat(id_detalle_pedido) AS ids_detalle FROM fact_ventas GROUP BY id_pedido, numero_linea HAVING COUNT(*) > 1;
-- @test DM-UN-07 | Unicidad | HALLAZGO numero_linea no consecutivo (1..n) dentro del pedido en fact_ventas (pedidos afectados) | CONTROL | 0
SELECT COUNT(*) FROM (SELECT id_pedido FROM fact_ventas GROUP BY id_pedido HAVING MIN(numero_linea) <> 1 OR MAX(numero_linea) <> COUNT(*) OR COUNT(DISTINCT numero_linea) <> COUNT(*));

/* ---------------- Medidas: exactitud ---------------- */
-- @test DM-ME-01 | Exactitud | importe_venta <> cantidad x precio_unidad | CONTROL | 0
SELECT COUNT(*) FROM fact_ventas WHERE importe_venta <> cantidad * precio_unidad;
-- @test DM-ME-02 | Exactitud | margen_bruto <> importe_venta - costo_total | CONTROL | 0
SELECT COUNT(*) FROM fact_ventas WHERE margen_bruto <> importe_venta - costo_total;
-- @test DM-ME-03 | Validez | cantidad o precio_unidad no positivos en fact_ventas | CONTROL | 0
SELECT COUNT(*) FROM fact_ventas WHERE cantidad <= 0 OR precio_unidad <= 0;
-- @test DM-ME-04 | Validez | total_pago no positivo en fact_pagos | CONTROL | 0
SELECT COUNT(*) FROM fact_pagos WHERE total_pago <= 0;
-- @test DM-ME-05 | Conciliacion | importe de ventas del DM = origen 217.738 menos linea duplicada 700 | CONTROL | 217038
SELECT SUM(importe_venta) FROM fact_ventas;
-- @test DM-ME-06 | Conciliacion | pagos del DM = origen | CONTROL | 197940
SELECT SUM(total_pago) FROM fact_pagos;
-- @test DM-ME-07 | Conciliacion | unidades vendidas del DM = origen menos duplicado (8.540 - 10) | CONTROL | 8530
SELECT SUM(cantidad) FROM fact_ventas;
-- @test DM-ME-08 | Aditividad | la suma por anio (dim_tiempo) = total: ningun hecho se pierde al unir la dimension de fecha | CONTROL | 0
SELECT ABS((SELECT SUM(importe_venta) FROM fact_ventas) - (SELECT SUM(s) FROM (SELECT SUM(f.importe_venta) AS s FROM fact_ventas f JOIN dim_tiempo t ON t.sk_tiempo = f.sk_tiempo_pedido GROUP BY t.anio)));
-- @test DM-ME-09 | Aditividad | la suma por categoria (dim_producto) = total | CONTROL | 0
SELECT ABS((SELECT SUM(importe_venta) FROM fact_ventas) - (SELECT SUM(s) FROM (SELECT SUM(f.importe_venta) AS s FROM fact_ventas f JOIN dim_producto p ON p.sk_producto = f.sk_producto GROUP BY p.categoria)));
-- @test DM-ME-10 | Aditividad | la suma por pais del cliente = total | CONTROL | 0
SELECT ABS((SELECT SUM(importe_venta) FROM fact_ventas) - (SELECT SUM(s) FROM (SELECT SUM(f.importe_venta) AS s FROM fact_ventas f JOIN dim_cliente c ON c.sk_cliente = f.sk_cliente GROUP BY c.pais)));
-- @test DM-ME-11 | Razonabilidad | lineas con precio atipico marcadas (DQ12) | CONTROL | 5
SELECT SUM(ind_precio_atipico) FROM fact_ventas;
-- @test DM-ME-12 | Razonabilidad | impacto de las lineas atipicas en el margen bruto (EA3 informa -45.338) | CONTROL | -45338
SELECT SUM(margen_bruto) FROM fact_ventas WHERE ind_precio_atipico = 1;

/* ---------------- Fechas y estado ---------------- */
-- @test DM-FE-01 | Consistencia | entrega anterior al pedido en fact_ventas | CONTROL | 0
SELECT COUNT(*) FROM fact_ventas WHERE sk_tiempo_entrega <> -1 AND sk_tiempo_entrega < sk_tiempo_pedido;
-- @test DM-FE-02 | Consistencia | entrega informada en pedido no entregado | CONTROL | 0
SELECT COUNT(*) FROM fact_ventas f JOIN dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido WHERE e.estado <> 'Entregado' AND f.sk_tiempo_entrega <> -1;
-- @test DM-FE-03 | Consistencia | retraso calculado con fechas invalidas o sin entrega | CONTROL | 0
SELECT COUNT(*) FROM fact_ventas WHERE dias_retraso_entrega IS NOT NULL AND (ind_fechas_validas = 0 OR sk_tiempo_entrega = -1);
-- @test DM-FE-04 | Consistencia | pedidos entregados sin fecha de entrega valida (miembro -1) | OBSERVACION | 11
SELECT COUNT(*) FROM fact_ventas f JOIN dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido WHERE e.estado = 'Entregado' AND f.sk_tiempo_entrega = -1;
-- @test DM-FE-05 | Consistencia | es_venta_efectiva incoherente con el estado (Rechazado = 0, resto = 1) | CONTROL | 0
SELECT COUNT(*) FROM dim_estado_pedido WHERE (estado = 'Rechazado' AND es_venta_efectiva <> 0) OR (estado <> 'Rechazado' AND es_venta_efectiva <> 1);

/* ---------------- dim_tiempo ---------------- */
-- @test DM-TI-01 | Validez | sk_tiempo <> AAAAMMDD de la fecha | CONTROL | 0
SELECT COUNT(*) FROM dim_tiempo WHERE sk_tiempo <> -1 AND sk_tiempo <> CAST(strftime('%Y%m%d', fecha) AS INT);
-- @test DM-TI-02 | Completitud | huecos en el calendario (dias consecutivos faltantes) | CONTROL | 0
SELECT COUNT(*) FROM dim_tiempo a WHERE a.fecha IS NOT NULL AND a.fecha < '2009-12-31'
  AND NOT EXISTS (SELECT 1 FROM dim_tiempo b WHERE b.fecha = date(a.fecha, '+1 day'));
-- @test DM-TI-03 | Validez | dia_semana / nombre_dia / es_fin_semana incoherentes con la fecha | CONTROL | 0
SELECT COUNT(*) FROM dim_tiempo WHERE fecha IS NOT NULL AND (
       dia_semana <> (CAST(strftime('%w', fecha) AS INT) + 6) % 7 + 1
    OR es_fin_semana <> CASE WHEN (CAST(strftime('%w', fecha) AS INT) + 6) % 7 + 1 >= 6 THEN 1 ELSE 0 END
    OR trimestre <> (CAST(strftime('%m', fecha) AS INT) + 2) / 3
    OR anio <> CAST(strftime('%Y', fecha) AS INT) OR mes <> CAST(strftime('%m', fecha) AS INT) OR dia <> CAST(strftime('%d', fecha) AS INT));
-- @test DM-TI-04 | Validez | miembro -1 ('Sin fecha') presente exactamente una vez | CONTROL | 1
SELECT COUNT(*) FROM dim_tiempo WHERE sk_tiempo = -1 AND fecha IS NULL;
-- @test DM-TI-05 | Validez | anio fuera de 2006-2009 en dim_tiempo (sin contar el miembro -1) | CONTROL | 0
SELECT COUNT(*) FROM dim_tiempo WHERE sk_tiempo <> -1 AND anio NOT BETWEEN 2006 AND 2009;

/* ---------------- dim_cliente / dim_producto / dim_empleado ---------------- */
-- @test DM-DI-01 | Completitud | atributos NULL o vacios en dim_producto (nombre, categoria, proveedor, dimensiones) | CONTROL | 0
SELECT COUNT(*) FROM dim_producto WHERE TRIM(COALESCE(nombre,'')) = '' OR TRIM(COALESCE(categoria,'')) = ''
  OR TRIM(COALESCE(proveedor,'')) = '' OR TRIM(COALESCE(dimensiones,'')) = '';
-- @test DM-DI-02 | Completitud | atributos NULL o vacios en dim_cliente (nombre, contacto, ciudad, region, pais) | CONTROL | 0
SELECT COUNT(*) FROM dim_cliente WHERE TRIM(COALESCE(nombre_cliente,'')) = '' OR TRIM(COALESCE(nombre_contacto,'')) = ''
  OR TRIM(COALESCE(ciudad,'')) = '' OR TRIM(COALESCE(region,'')) = '' OR TRIM(COALESCE(pais,'')) = '';
-- @test DM-DI-03 | Completitud | atributos NULL o vacios en dim_empleado (nombre, puesto, jefe, oficina) | CONTROL | 0
SELECT COUNT(*) FROM dim_empleado WHERE TRIM(COALESCE(nombre_completo,'')) = '' OR TRIM(COALESCE(puesto,'')) = ''
  OR TRIM(COALESCE(nombre_jefe,'')) = '' OR TRIM(COALESCE(codigo_oficina,'')) = '' OR TRIM(COALESCE(ciudad_oficina,'')) = '';
-- @test DM-DI-04 | Validez | paises no estandarizados en dim_cliente / dim_empleado | CONTROL | 0
SELECT (SELECT COUNT(*) FROM dim_cliente WHERE pais NOT IN ('España','Estados Unidos','Francia','Reino Unido','Australia','Japón'))
     + (SELECT COUNT(*) FROM dim_empleado WHERE pais_oficina NOT IN ('España','Estados Unidos','Francia','Reino Unido','Australia','Japón'));
-- @test DM-DI-05 | Validez | caracteres corruptos (Ã, Â) o escapes (\) en dim_cliente / dim_producto | CONTROL | 0
SELECT (SELECT COUNT(*) FROM dim_cliente WHERE instr(concat_ws('|',nombre_cliente,nombre_contacto,direccion,ciudad),'Ã') > 0 OR instr(concat_ws('|',nombre_cliente,nombre_contacto,direccion,ciudad),'Â') > 0)
     + (SELECT COUNT(*) FROM dim_producto WHERE instr(concat_ws('|',nombre,proveedor),'Ã') > 0 OR instr(concat_ws('|',nombre,proveedor),'Â') > 0 OR instr(nombre, char(92)) > 0);
-- @test DM-DI-06 | Validez | segmento_credito o rango_precio incoherentes con el valor numerico | CONTROL | 0
SELECT (SELECT COUNT(*) FROM dim_cliente WHERE (segmento_credito='Bajo' AND limite_credito>=10000) OR (segmento_credito='Medio' AND (limite_credito<10000 OR limite_credito>=50000)) OR (segmento_credito='Alto' AND limite_credito<50000))
     + (SELECT COUNT(*) FROM dim_producto WHERE (rango_precio='Economico' AND precio_venta_lista>=10) OR (rango_precio='Medio' AND (precio_venta_lista<10 OR precio_venta_lista>=50)) OR (rango_precio='Premium' AND precio_venta_lista<50));
-- @test DM-DI-07 | Consistencia | margen_unitario_lista <> precio_venta_lista - precio_proveedor | CONTROL | 0
SELECT COUNT(*) FROM dim_producto WHERE margen_unitario_lista <> precio_venta_lista - precio_proveedor;
-- @test DM-DI-08 | Consistencia | exactamente un empleado 'Sin jefe (nivel máximo)' | CONTROL | 1
SELECT COUNT(*) FROM dim_empleado WHERE nombre_jefe = 'Sin jefe (nivel máximo)';
-- @test DM-DI-09 | Consistencia | region con granularidad mezclada (EMEA, APAC, codigos de estado, distritos) (17 empleados en 6 oficinas + 5 clientes 'Sin región') | OBSERVACION | 22
SELECT (SELECT COUNT(*) FROM dim_empleado WHERE region_oficina IN ('EMEA','APAC','CA','MA','Chiyoda-Ku'))
     + (SELECT COUNT(*) FROM dim_cliente WHERE region = 'Sin región');
-- @test DM-DI-10 | Razonabilidad | productos con costo 0 (margen 100% artificial) en dim_producto | OBSERVACION | 10
SELECT COUNT(*) FROM dim_producto WHERE precio_proveedor = 0;
-- @test DM-DI-11 | Validez | nombre de cliente que empieza en minuscula (inconsistencia de formato) | OBSERVACION | 1
SELECT COUNT(*) FROM dim_cliente WHERE SUBSTR(nombre_cliente, 1, 1) GLOB '[a-z]';

/* ---------------- Consistencia entre hechos y negocio ---------------- */
-- @test DM-NE-01 | Consistencia | clientes cuyos pagos superan sus ventas efectivas (7 de 18 pagadores; el pago no referencia un pedido) | OBSERVACION | 7
SELECT COUNT(*) FROM (SELECT c.sk_cliente FROM dim_cliente c
  JOIN (SELECT sk_cliente, SUM(total_pago) AS pagado FROM fact_pagos GROUP BY sk_cliente) p ON p.sk_cliente = c.sk_cliente
  LEFT JOIN (SELECT f.sk_cliente, SUM(f.importe_venta) AS vendido FROM fact_ventas f JOIN dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
             WHERE e.es_venta_efectiva = 1 GROUP BY f.sk_cliente) v ON v.sk_cliente = c.sk_cliente
  WHERE p.pagado > COALESCE(v.vendido, 0));
-- @detalle DM-NE-01
SELECT c.nombre_cliente, p.pagado, COALESCE(v.vendido, 0) AS vendido_efectivo FROM dim_cliente c
  JOIN (SELECT sk_cliente, SUM(total_pago) AS pagado FROM fact_pagos GROUP BY sk_cliente) p ON p.sk_cliente = c.sk_cliente
  LEFT JOIN (SELECT f.sk_cliente, SUM(f.importe_venta) AS vendido FROM fact_ventas f JOIN dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
             WHERE e.es_venta_efectiva = 1 GROUP BY f.sk_cliente) v ON v.sk_cliente = c.sk_cliente
  WHERE p.pagado > COALESCE(v.vendido, 0);
