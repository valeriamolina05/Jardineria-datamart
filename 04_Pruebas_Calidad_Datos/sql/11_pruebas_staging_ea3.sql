/* =====================================================================
   SUITE STAGING (EA3) - capas stg_* (copia fiel) y trf_* (datos limpios)
   Mismo formato que 10_pruebas_origen_ea3.sql.
   Aqui los CONTROL deben dar 0: las anomalias detectadas en el origen ya
   tienen que estar corregidas en trf_*.
   ===================================================================== */

/* ---------------- Extraccion: stg_* es copia fiel del origen ---------------- */
-- @test STG-EX-01 | Conciliacion | filas stg_* = filas del origen (8 tablas, diferencias absolutas) | CONTROL | 0
SELECT ABS((SELECT COUNT(*) FROM stg_oficina) - (SELECT COUNT(*) FROM oficina))
     + ABS((SELECT COUNT(*) FROM stg_empleado) - (SELECT COUNT(*) FROM empleado))
     + ABS((SELECT COUNT(*) FROM stg_categoria_producto) - (SELECT COUNT(*) FROM Categoria_producto))
     + ABS((SELECT COUNT(*) FROM stg_cliente) - (SELECT COUNT(*) FROM cliente))
     + ABS((SELECT COUNT(*) FROM stg_producto) - (SELECT COUNT(*) FROM producto))
     + ABS((SELECT COUNT(*) FROM stg_pedido) - (SELECT COUNT(*) FROM pedido))
     + ABS((SELECT COUNT(*) FROM stg_detalle_pedido) - (SELECT COUNT(*) FROM detalle_pedido))
     + ABS((SELECT COUNT(*) FROM stg_pago) - (SELECT COUNT(*) FROM pago));
-- @test STG-EX-02 | Conciliacion | importe del detalle en stg = origen | CONTROL | 0
SELECT ABS((SELECT SUM(cantidad * precio_unidad) FROM stg_detalle_pedido) - (SELECT SUM(cantidad * precio_unidad) FROM detalle_pedido));
-- @test STG-EX-03 | Conciliacion | importe de pagos en stg = origen | CONTROL | 0
SELECT ABS((SELECT SUM(total) FROM stg_pago) - (SELECT SUM(total) FROM pago));
-- @test STG-EX-04 | Fidelidad | filas del origen cuyo contenido difiere en stg_cliente (comparacion campo a campo) | CONTROL | 0
SELECT COUNT(*) FROM cliente c JOIN stg_cliente s ON s.id_cliente = c.ID_cliente
WHERE c.nombre_cliente IS NOT s.nombre_cliente OR c.ciudad IS NOT s.ciudad OR c.region IS NOT s.region OR c.pais IS NOT s.pais
   OR c.limite_credito IS NOT s.limite_credito OR c.ID_empleado_rep_ventas IS NOT s.id_empleado_rep_ventas;
-- @test STG-EX-05 | Fidelidad | filas del origen cuyo contenido difiere en stg_detalle_pedido | CONTROL | 0
SELECT COUNT(*) FROM detalle_pedido d JOIN stg_detalle_pedido s ON s.id_detalle_pedido = d.ID_detalle_pedido
WHERE d.ID_pedido IS NOT s.id_pedido OR d.ID_producto IS NOT s.id_producto OR d.cantidad IS NOT s.cantidad
   OR d.precio_unidad IS NOT s.precio_unidad OR d.numero_linea IS NOT s.numero_linea;

/* ---------------- Transformacion: conciliacion de filas ---------------- */
-- @test STG-TR-01 | Conciliacion | trf_cliente conserva los 36 ids (35 canonicos + 1 duplicado marcado) | CONTROL | 36
SELECT COUNT(*) FROM trf_cliente;
-- @test STG-TR-02 | Conciliacion | trf_detalle = stg_detalle - lineas duplicadas exactas (318 - 1) | CONTROL | 317
SELECT COUNT(*) FROM trf_detalle;
-- @test STG-TR-03 | Conciliacion | trf_pedido, trf_producto, trf_empleado, trf_oficina, trf_pago sin perdida de filas (diferencia absoluta) | CONTROL | 0
SELECT ABS((SELECT COUNT(*) FROM trf_pedido) - (SELECT COUNT(*) FROM stg_pedido))
     + ABS((SELECT COUNT(*) FROM trf_producto) - (SELECT COUNT(*) FROM stg_producto))
     + ABS((SELECT COUNT(*) FROM trf_empleado) - (SELECT COUNT(*) FROM stg_empleado))
     + ABS((SELECT COUNT(*) FROM trf_oficina) - (SELECT COUNT(*) FROM stg_oficina))
     + ABS((SELECT COUNT(*) FROM trf_pago) - (SELECT COUNT(*) FROM stg_pago));
-- @test STG-TR-04 | Conciliacion | importe trf_detalle = origen - linea duplicada eliminada (217.738 - 700) | CONTROL | 217038
SELECT SUM(importe_venta) FROM trf_detalle;
-- @test STG-TR-05 | Conciliacion | total trf_pago = origen | CONTROL | 197940
SELECT SUM(total) FROM trf_pago;

/* ---------------- Transformacion: las anomalias del origen quedaron corregidas ---------------- */
-- @test STG-DQ-01 | Unicidad | DQ01 clientes canonicos duplicados en trf_cliente (nombre+telefono+ciudad) | CONTROL | 0
SELECT COUNT(*) FROM (SELECT UPPER(nombre_cliente), telefono, UPPER(ciudad) FROM trf_cliente WHERE ind_duplicado = 0
                      GROUP BY UPPER(nombre_cliente), telefono, UPPER(ciudad) HAVING COUNT(*) > 1);
-- @test STG-DQ-02 | Consistencia | DQ01 pedidos o pagos que siguen apuntando a un cliente duplicado (no canonico) | CONTROL | 0
SELECT (SELECT COUNT(*) FROM trf_pedido p JOIN trf_cliente c ON c.id_cliente_origen = p.id_cliente_canonico WHERE c.ind_duplicado = 1)
     + (SELECT COUNT(*) FROM trf_pago p JOIN trf_cliente c ON c.id_cliente_origen = p.id_cliente_canonico WHERE c.ind_duplicado = 1);
-- @test STG-DQ-03 | Unicidad | DQ02 lineas duplicadas exactas en trf_detalle | CONTROL | 0
SELECT COUNT(*) FROM (SELECT id_pedido, id_producto, cantidad, precio_unidad, numero_linea FROM trf_detalle
                      GROUP BY id_pedido, id_producto, cantidad, precio_unidad, numero_linea HAVING COUNT(*) > 1);
-- @test STG-DQ-04 | Consistencia | DQ03/DQ05/DQ06 fecha_entrega informada en pedido no entregado o anterior al pedido en trf_pedido | CONTROL | 0
SELECT COUNT(*) FROM trf_pedido WHERE (fecha_entrega IS NOT NULL AND estado <> 'Entregado') OR fecha_entrega < fecha_pedido;
-- @test STG-DQ-05 | Consistencia | pedido con fechas incoherentes que quedo marcado como valido (ind_fechas_validas = 1) | CONTROL | 0
SELECT COUNT(*) FROM trf_pedido WHERE ind_fechas_validas = 1 AND (fecha_esperada < fecha_pedido OR (estado = 'Entregado' AND fecha_entrega IS NULL));
-- @test STG-DQ-06 | Consistencia | dias_retraso calculado sobre fechas no validas | CONTROL | 0
SELECT COUNT(*) FROM trf_pedido WHERE dias_retraso IS NOT NULL AND (ind_fechas_validas = 0 OR fecha_entrega IS NULL);
-- @test STG-DQ-07 | Validez | DQ07 caracteres corruptos (Ã, Â) que sobreviven en trf_cliente / trf_producto | CONTROL | 0
SELECT (SELECT COUNT(*) FROM trf_cliente WHERE instr(concat_ws('|',nombre_cliente,nombre_contacto,direccion,ciudad),'Ã') > 0 OR instr(concat_ws('|',nombre_cliente,nombre_contacto,direccion,ciudad),'Â') > 0)
     + (SELECT COUNT(*) FROM trf_producto WHERE instr(concat_ws('|',nombre,proveedor),'Ã') > 0 OR instr(concat_ws('|',nombre,proveedor),'Â') > 0);
-- @test STG-DQ-08 | Validez | DQ13 nombres de producto con escape sobrante (\") en trf_producto | CONTROL | 0
SELECT COUNT(*) FROM trf_producto WHERE instr(nombre, char(92)) > 0;
-- @test STG-DQ-09 | Validez | DQ08 paises fuera del catalogo estandar en trf_cliente / trf_oficina | CONTROL | 0
SELECT (SELECT COUNT(*) FROM trf_cliente WHERE pais NOT IN ('España','Estados Unidos','Francia','Reino Unido','Australia','Japón'))
     + (SELECT COUNT(*) FROM trf_oficina WHERE pais NOT IN ('España','Estados Unidos','Francia','Reino Unido','Australia','Japón'));
-- @test STG-DQ-10 | Validez | DQ09 regiones alias (Fuenlabrada, Islas Canarias, Barcelona...) que sobreviven en trf_* | CONTROL | 0
SELECT (SELECT COUNT(*) FROM trf_cliente WHERE region IN ('Fuenlabrada','Islas Canarias','Barcelona','Cadiz','Miami','Castilla-LaMancha'))
     + (SELECT COUNT(*) FROM trf_oficina WHERE region IN ('Fuenlabrada','Islas Canarias','Barcelona','Cadiz','Miami','Castilla-LaMancha'));
-- @test STG-DQ-11 | Completitud | DQ10/DQ11 textos con espacios sobrantes o vacios en trf_producto | CONTROL | 0
SELECT COUNT(*) FROM trf_producto WHERE length(nombre) <> length(TRIM(nombre)) OR length(proveedor) <> length(TRIM(proveedor))
  OR length(codigo_producto) <> length(TRIM(codigo_producto)) OR TRIM(dimensiones) = '' OR TRIM(proveedor) = '';
-- @test STG-DQ-12 | Completitud | atributos NULL o vacios en trf_cliente (region, pais, contacto, segmento) | CONTROL | 0
SELECT COUNT(*) FROM trf_cliente WHERE region IS NULL OR TRIM(region) = '' OR pais IS NULL OR TRIM(pais) = ''
  OR nombre_contacto IS NULL OR TRIM(nombre_contacto) = '' OR segmento_credito IS NULL;
-- @test STG-DQ-13 | Razonabilidad | DQ12 lineas con precio atipico marcadas en trf_detalle | CONTROL | 5
SELECT SUM(ind_precio_atipico) FROM trf_detalle;
-- @test STG-DQ-14 | Exactitud | importe_venta <> cantidad x precio_unidad en trf_detalle | CONTROL | 0
SELECT COUNT(*) FROM trf_detalle WHERE importe_venta <> cantidad * precio_unidad;
-- @test STG-DQ-15 | Exactitud | segmento de credito inconsistente con limite_credito (Bajo <10.000, Medio <50.000, Alto) | CONTROL | 0
SELECT COUNT(*) FROM trf_cliente WHERE (segmento_credito = 'Bajo' AND limite_credito >= 10000)
   OR (segmento_credito = 'Medio' AND (limite_credito < 10000 OR limite_credito >= 50000))
   OR (segmento_credito = 'Alto' AND limite_credito < 50000);
-- @test STG-DQ-16 | Exactitud | rango de precio inconsistente con precio_venta (Economico <10, Medio <50, Premium) | CONTROL | 0
SELECT COUNT(*) FROM trf_producto WHERE (rango_precio = 'Economico' AND precio_venta >= 10)
   OR (rango_precio = 'Medio' AND (precio_venta < 10 OR precio_venta >= 50)) OR (rango_precio = 'Premium' AND precio_venta < 50);

/* ---------------- Integridad referencial dentro de trf_* ---------------- */
-- @test STG-RI-01 | Integridad referencial | trf_pedido sin cliente canonico | CONTROL | 0
SELECT COUNT(*) FROM trf_pedido p LEFT JOIN trf_cliente c ON c.id_cliente_origen = p.id_cliente_canonico WHERE c.id_cliente_origen IS NULL;
-- @test STG-RI-02 | Integridad referencial | trf_detalle sin pedido o sin producto | CONTROL | 0
SELECT (SELECT COUNT(*) FROM trf_detalle d LEFT JOIN trf_pedido p ON p.id_pedido = d.id_pedido WHERE p.id_pedido IS NULL)
     + (SELECT COUNT(*) FROM trf_detalle d LEFT JOIN trf_producto p ON p.id_producto = d.id_producto WHERE p.id_producto IS NULL);
-- @test STG-RI-03 | Integridad referencial | trf_pago sin cliente | CONTROL | 0
SELECT COUNT(*) FROM trf_pago p LEFT JOIN trf_cliente c ON c.id_cliente_origen = p.id_cliente_canonico WHERE c.id_cliente_origen IS NULL;
-- @test STG-RI-04 | Integridad referencial | trf_cliente sin empleado representante en trf_empleado | CONTROL | 0
SELECT COUNT(*) FROM trf_cliente c LEFT JOIN trf_empleado e ON e.id_empleado = c.id_empleado_rep_ventas WHERE e.id_empleado IS NULL;

/* ---------------- Hallazgo nuevo: numero_linea no es unico por pedido tampoco en trf_detalle ---------------- */
-- @test STG-DQ-17 | Unicidad | HALLAZGO numero_linea repetido dentro de un pedido en trf_detalle (grupos pedido+linea repetidos) | CONTROL | 0
SELECT COUNT(*) FROM (SELECT id_pedido, numero_linea FROM trf_detalle GROUP BY id_pedido, numero_linea HAVING COUNT(*) > 1);
