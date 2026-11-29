/* =====================================================================
   SUITE ORIGEN (EA3) - perfilado de calidad sobre la base 'jardineria'
   Formato de cada prueba (lo lee ejecutar_pruebas_calidad.py):
     (doble guion) @test ID | DIMENSION | DESCRIPCION | TIPO | ESPERADO
     SELECT <un solo valor>;
   Una linea "(doble guion) @detalle ID" seguida de un SELECT lista los
   registros afectados de esa prueba (se vuelcan a detalle_anomalias.csv).
   TIPO:
     CONTROL      regla que DEBE cumplirse (normalmente 0 violaciones).
     DETECCION    anomalia conocida en el dato crudo; ESPERADO = numero de casos
                  que documento EA3 en dq_incidencias.csv. La prueba pasa si el
                  conteo independiente coincide.
     OBSERVACION  caracteristica del dato que no se corrige (decision de negocio);
                  ESPERADO = conteo observado, para detectar si cambia.
     HALLAZGO     anomalia NUEVA, no registrada por EA3; ESPERADO = casos hallados.
   ===================================================================== */

/* ---------------- 1. Integridad referencial (los 8 enlaces del modelo) ---------------- */
-- @test ORI-RI-01 | Integridad referencial | pedido -> cliente: pedidos sin cliente | CONTROL | 0
SELECT COUNT(*) FROM pedido p LEFT JOIN cliente c ON c.ID_cliente = p.ID_cliente WHERE c.ID_cliente IS NULL;
-- @test ORI-RI-02 | Integridad referencial | detalle_pedido -> pedido: lineas sin pedido | CONTROL | 0
SELECT COUNT(*) FROM detalle_pedido d LEFT JOIN pedido p ON p.ID_pedido = d.ID_pedido WHERE p.ID_pedido IS NULL;
-- @test ORI-RI-03 | Integridad referencial | detalle_pedido -> producto: lineas sin producto | CONTROL | 0
SELECT COUNT(*) FROM detalle_pedido d LEFT JOIN producto p ON p.ID_producto = d.ID_producto WHERE p.ID_producto IS NULL;
-- @test ORI-RI-04 | Integridad referencial | producto -> categoria: productos sin categoria | CONTROL | 0
SELECT COUNT(*) FROM producto p LEFT JOIN Categoria_producto c ON c.Id_Categoria = p.Categoria WHERE c.Id_Categoria IS NULL;
-- @test ORI-RI-05 | Integridad referencial | cliente -> empleado: representante inexistente | CONTROL | 0
SELECT COUNT(*) FROM cliente c LEFT JOIN empleado e ON e.ID_empleado = c.ID_empleado_rep_ventas WHERE c.ID_empleado_rep_ventas IS NOT NULL AND e.ID_empleado IS NULL;
-- @test ORI-RI-06 | Integridad referencial | empleado -> oficina: empleados sin oficina | CONTROL | 0
SELECT COUNT(*) FROM empleado e LEFT JOIN oficina o ON o.ID_oficina = e.ID_oficina WHERE o.ID_oficina IS NULL;
-- @test ORI-RI-07 | Integridad referencial | empleado -> jefe: jefe inexistente | CONTROL | 0
SELECT COUNT(*) FROM empleado e LEFT JOIN empleado j ON j.ID_empleado = e.ID_jefe WHERE e.ID_jefe IS NOT NULL AND j.ID_empleado IS NULL;
-- @test ORI-RI-08 | Integridad referencial | pago -> cliente: pagos sin cliente | CONTROL | 0
SELECT COUNT(*) FROM pago p LEFT JOIN cliente c ON c.ID_cliente = p.ID_cliente WHERE c.ID_cliente IS NULL;

/* ---------------- 2. Unicidad ---------------- */
-- @test ORI-UN-01 | Unicidad | codigo de producto repetido | CONTROL | 0
SELECT COUNT(*) FROM (SELECT CodigoProducto FROM producto GROUP BY CodigoProducto HAVING COUNT(*) > 1);
-- @test ORI-UN-02 | Unicidad | id_transaccion de pago repetido | CONTROL | 0
SELECT COUNT(*) FROM (SELECT id_transaccion FROM pago GROUP BY id_transaccion HAVING COUNT(*) > 1);
-- @test ORI-UN-03 | Unicidad | codigo de oficina repetido | CONTROL | 0
SELECT COUNT(*) FROM (SELECT Descripcion FROM oficina GROUP BY Descripcion HAVING COUNT(*) > 1);
-- @test ORI-UN-04 | Unicidad | email de empleado repetido | CONTROL | 0
SELECT COUNT(*) FROM (SELECT LOWER(email) FROM empleado GROUP BY LOWER(email) HAVING COUNT(*) > 1);
-- @test ORI-UN-05 | Unicidad | DQ01 cliente duplicado (mismo nombre + telefono + ciudad) | DETECCION | 1
SELECT COUNT(*) FROM cliente c WHERE EXISTS (SELECT 1 FROM cliente d WHERE d.ID_cliente < c.ID_cliente
  AND UPPER(TRIM(d.nombre_cliente)) = UPPER(TRIM(c.nombre_cliente)) AND TRIM(d.telefono) = TRIM(c.telefono)
  AND UPPER(TRIM(d.ciudad)) = UPPER(TRIM(c.ciudad)));
-- @detalle ORI-UN-05
SELECT c.ID_cliente, c.nombre_cliente, c.telefono, c.ciudad FROM cliente c WHERE EXISTS (SELECT 1 FROM cliente d WHERE d.ID_cliente < c.ID_cliente
  AND UPPER(TRIM(d.nombre_cliente)) = UPPER(TRIM(c.nombre_cliente)) AND TRIM(d.telefono) = TRIM(c.telefono));
-- @test ORI-UN-06 | Unicidad | DQ02 linea de detalle duplicada exacta (pedido, producto, cantidad, precio, linea) | DETECCION | 1
SELECT COUNT(*) FROM detalle_pedido d WHERE EXISTS (SELECT 1 FROM detalle_pedido e WHERE e.ID_detalle_pedido < d.ID_detalle_pedido
  AND e.ID_pedido = d.ID_pedido AND e.ID_producto = d.ID_producto AND e.cantidad = d.cantidad
  AND e.precio_unidad = d.precio_unidad AND e.numero_linea = d.numero_linea);
-- @detalle ORI-UN-06
SELECT d.ID_detalle_pedido, d.ID_pedido, d.ID_producto, d.cantidad, d.precio_unidad FROM detalle_pedido d WHERE EXISTS (SELECT 1 FROM detalle_pedido e
  WHERE e.ID_detalle_pedido < d.ID_detalle_pedido AND e.ID_pedido = d.ID_pedido AND e.ID_producto = d.ID_producto
  AND e.cantidad = d.cantidad AND e.precio_unidad = d.precio_unidad AND e.numero_linea = d.numero_linea);
-- @test ORI-UN-07 | Unicidad | mismo producto repetido dentro de un pedido (cualquier cantidad/precio) | DETECCION | 1
SELECT COUNT(*) FROM (SELECT ID_pedido, ID_producto FROM detalle_pedido GROUP BY ID_pedido, ID_producto HAVING COUNT(*) > 1);
-- @test ORI-UN-08 | Unicidad | HALLAZGO numero_linea repetido o con huecos dentro de un mismo pedido (pedidos afectados) | HALLAZGO | 14
SELECT COUNT(*) FROM (SELECT ID_pedido FROM detalle_pedido GROUP BY ID_pedido
  HAVING COUNT(*) <> COUNT(DISTINCT numero_linea) OR MAX(numero_linea) <> COUNT(DISTINCT numero_linea) OR MIN(numero_linea) <> 1);
-- @detalle ORI-UN-08
SELECT ID_pedido, COUNT(*) AS lineas, COUNT(DISTINCT numero_linea) AS numeros_distintos, MIN(numero_linea) AS min_linea, MAX(numero_linea) AS max_linea
FROM detalle_pedido GROUP BY ID_pedido
HAVING COUNT(*) <> COUNT(DISTINCT numero_linea) OR MAX(numero_linea) <> COUNT(DISTINCT numero_linea) OR MIN(numero_linea) <> 1;

/* ---------------- 3. Completitud ---------------- */
-- @test ORI-CO-01 | Completitud | campos obligatorios de cliente vacios (nombre, ciudad, telefono) | CONTROL | 0
SELECT COUNT(*) FROM cliente WHERE TRIM(COALESCE(nombre_cliente,'')) = '' OR TRIM(COALESCE(ciudad,'')) = '' OR TRIM(COALESCE(telefono,'')) = '';
-- @test ORI-CO-02 | Completitud | cliente sin pais ni codigo postal ni representante ni limite de credito | CONTROL | 0
SELECT COUNT(*) FROM cliente WHERE pais IS NULL OR TRIM(pais) = '' OR codigo_postal IS NULL OR TRIM(codigo_postal) = ''
  OR ID_empleado_rep_ventas IS NULL OR limite_credito IS NULL;
-- @test ORI-CO-03 | Completitud | producto sin nombre, proveedor o categoria | CONTROL | 0
SELECT COUNT(*) FROM producto WHERE TRIM(COALESCE(nombre,'')) = '' OR TRIM(COALESCE(proveedor,'')) = '' OR Categoria IS NULL;
-- @test ORI-CO-04 | Completitud | empleado sin puesto o sin oficina | CONTROL | 0
SELECT COUNT(*) FROM empleado WHERE TRIM(COALESCE(puesto,'')) = '' OR ID_oficina IS NULL;
-- @test ORI-CO-05 | Completitud | exactamente un empleado sin jefe (el director general) | CONTROL | 1
SELECT COUNT(*) FROM empleado WHERE ID_jefe IS NULL;
-- @test ORI-CO-06 | Completitud | DQ09 cliente con region vacia (se reemplaza por 'Sin región') | DETECCION | 5
SELECT COUNT(*) FROM cliente WHERE region IS NULL OR TRIM(region) = '';
-- @test ORI-CO-07 | Completitud | pedido sin ninguna linea de detalle | OBSERVACION | 13
SELECT COUNT(*) FROM pedido p WHERE NOT EXISTS (SELECT 1 FROM detalle_pedido d WHERE d.ID_pedido = p.ID_pedido);
-- @test ORI-CO-08 | Completitud | categoria sin productos (Herbaceas) | OBSERVACION | 1
SELECT COUNT(*) FROM Categoria_producto c WHERE NOT EXISTS (SELECT 1 FROM producto p WHERE p.Categoria = c.Id_Categoria);
-- @test ORI-CO-09 | Completitud | cliente que nunca ha hecho un pedido | OBSERVACION | 17
SELECT COUNT(*) FROM cliente c WHERE NOT EXISTS (SELECT 1 FROM pedido p WHERE p.ID_cliente = c.ID_cliente);

/* ---------------- 4. Validez (dominios y rangos) ---------------- */
-- @test ORI-VA-01 | Validez | cantidad vendida <= 0 | CONTROL | 0
SELECT COUNT(*) FROM detalle_pedido WHERE cantidad <= 0;
-- @test ORI-VA-02 | Validez | precio_unidad <= 0 | CONTROL | 0
SELECT COUNT(*) FROM detalle_pedido WHERE precio_unidad <= 0;
-- @test ORI-VA-03 | Validez | precio_venta <= 0, stock negativo o precio_proveedor negativo | CONTROL | 0
SELECT COUNT(*) FROM producto WHERE precio_venta <= 0 OR cantidad_en_stock < 0 OR COALESCE(precio_proveedor, 0) < 0;
-- @test ORI-VA-04 | Validez | limite_credito negativo | CONTROL | 0
SELECT COUNT(*) FROM cliente WHERE limite_credito < 0;
-- @test ORI-VA-05 | Validez | pago con total <= 0 | CONTROL | 0
SELECT COUNT(*) FROM pago WHERE total <= 0;
-- @test ORI-VA-06 | Validez | estado de pedido fuera del dominio {Entregado, Pendiente, Rechazado} | CONTROL | 0
SELECT COUNT(*) FROM pedido WHERE estado NOT IN ('Entregado', 'Pendiente', 'Rechazado');
-- @test ORI-VA-07 | Validez | fechas de pedido/esperada/entrega/pago fuera del rango del calendario 2006-2009 | CONTROL | 0
SELECT COUNT(*) FROM pedido WHERE fecha_pedido NOT BETWEEN '2006-01-01' AND '2009-12-31'
  OR fecha_esperada NOT BETWEEN '2006-01-01' AND '2009-12-31'
  OR (fecha_entrega IS NOT NULL AND fecha_entrega NOT BETWEEN '2006-01-01' AND '2009-12-31');
-- @test ORI-VA-08 | Validez | fechas con formato no ISO (AAAA-MM-DD) | CONTROL | 0
SELECT (SELECT COUNT(*) FROM pedido WHERE fecha_pedido NOT GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' OR fecha_esperada NOT GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
          OR (fecha_entrega IS NOT NULL AND fecha_entrega NOT GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'))
     + (SELECT COUNT(*) FROM pago WHERE fecha_pago NOT GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]');
-- @test ORI-VA-09 | Validez | email de empleado sin formato usuario@dominio | CONTROL | 0
SELECT COUNT(*) FROM empleado WHERE email NOT LIKE '_%@_%._%';
-- @test ORI-VA-10 | Validez | forma de pago fuera del dominio {PayPal, Transferencia, Cheque} | CONTROL | 0
SELECT COUNT(*) FROM pago WHERE forma_pago NOT IN ('PayPal', 'Transferencia', 'Cheque');
-- @test ORI-VA-11 | Validez | DQ08 pais con nombre no estandar en cliente + oficina (Spain, EEUU, USA, France, United Kingdom, Inglaterra) | DETECCION | 37
SELECT (SELECT COUNT(*) FROM cliente WHERE pais NOT IN ('España','Estados Unidos','Francia','Reino Unido','Australia','Japón'))
     + (SELECT COUNT(*) FROM oficina WHERE pais NOT IN ('España','Estados Unidos','Francia','Reino Unido','Australia','Japón'));
-- @test ORI-VA-12 | Validez | DQ07 caracteres corruptos de codificacion (mojibake) en cliente + producto | DETECCION | 3
SELECT (SELECT COUNT(*) FROM cliente WHERE instr(concat_ws('|',nombre_cliente,nombre_contacto,apellido_contacto,linea_direccion1,linea_direccion2,ciudad),'Ã') > 0
                                        OR instr(concat_ws('|',nombre_cliente,nombre_contacto,apellido_contacto,linea_direccion1,linea_direccion2,ciudad),'Â') > 0)
     + (SELECT COUNT(*) FROM producto WHERE instr(concat_ws('|',nombre,proveedor),'Ã') > 0 OR instr(concat_ws('|',nombre,proveedor),'Â') > 0);
-- @detalle ORI-VA-12
SELECT 'cliente' AS tabla, ID_cliente AS id, nombre_cliente || ' | ' || COALESCE(nombre_contacto,'') || ' | ' || COALESCE(linea_direccion1,'') AS texto
FROM cliente WHERE instr(concat_ws('|',nombre_cliente,nombre_contacto,apellido_contacto,linea_direccion1,linea_direccion2,ciudad),'Ã') > 0
   OR instr(concat_ws('|',nombre_cliente,nombre_contacto,apellido_contacto,linea_direccion1,linea_direccion2,ciudad),'Â') > 0
UNION ALL SELECT 'producto', ID_producto, nombre || ' | ' || proveedor FROM producto
WHERE instr(concat_ws('|',nombre,proveedor),'Ã') > 0 OR instr(concat_ws('|',nombre,proveedor),'Â') > 0;
-- @test ORI-VA-13 | Validez | DQ13 nombre de producto con caracter de escape sobrante (\") | DETECCION | 15
SELECT COUNT(*) FROM producto WHERE instr(nombre, char(92) || '"') > 0;
-- @test ORI-VA-14 | Validez | codigo de producto sin formato LL-nnn (herramientas con codigo numerico) | OBSERVACION | 4
SELECT COUNT(*) FROM producto WHERE CodigoProducto NOT GLOB '[A-Z][A-Z]-[0-9]*';

/* ---------------- 5. Consistencia entre campos y en el tiempo ---------------- */
-- @test ORI-CS-01 | Consistencia | DQ03 pedido Entregado sin fecha de entrega | DETECCION | 3
SELECT COUNT(*) FROM pedido WHERE estado = 'Entregado' AND fecha_entrega IS NULL;
-- @test ORI-CS-02 | Consistencia | DQ04 fecha_esperada anterior a fecha_pedido | DETECCION | 4
SELECT COUNT(*) FROM pedido WHERE fecha_esperada < fecha_pedido;
-- @test ORI-CS-03 | Consistencia | DQ05 fecha_entrega anterior a fecha_pedido (pedido Entregado) | DETECCION | 2
SELECT COUNT(*) FROM pedido WHERE estado = 'Entregado' AND fecha_entrega < fecha_pedido;
-- @test ORI-CS-04 | Consistencia | DQ06 fecha_entrega informada en pedido NO entregado | DETECCION | 16
SELECT COUNT(*) FROM pedido WHERE fecha_entrega IS NOT NULL AND estado <> 'Entregado';
-- @detalle ORI-CS-04
SELECT ID_pedido, estado, fecha_pedido, fecha_esperada, fecha_entrega FROM pedido WHERE fecha_entrega IS NOT NULL AND estado <> 'Entregado';
-- @test ORI-CS-05 | Consistencia | pagos registrados a nombre del cliente duplicado (ids 5 y 11; ninguno en el 11) | OBSERVACION | 1
SELECT COUNT(*) FROM pago WHERE ID_cliente IN (5, 11);
-- @test ORI-CS-06 | Consistencia | DQ10 espacios sobrantes al inicio o final en codigo, nombre o proveedor de producto | DETECCION | 47
SELECT COUNT(*) FROM producto WHERE length(nombre) <> length(TRIM(nombre)) OR length(proveedor) <> length(TRIM(proveedor))
  OR length(CodigoProducto) <> length(TRIM(CodigoProducto));
-- @test ORI-CS-07 | Consistencia | DQ11 cadenas vacias en lugar de NULL (oficina.linea_direccion2 + producto.dimensiones) | DETECCION | 65
SELECT (SELECT COUNT(*) FROM oficina WHERE linea_direccion2 IS NOT NULL AND TRIM(linea_direccion2) = '')
     + (SELECT COUNT(*) FROM producto WHERE dimensiones IS NOT NULL AND TRIM(dimensiones) = '');
-- @test ORI-CS-08 | Consistencia | DQ09 region no estandar (alias o ciudad en el campo region) en cliente + oficina | DETECCION | 12
SELECT (SELECT COUNT(*) FROM cliente WHERE region IS NULL OR TRIM(region) IN ('','Fuenlabrada','Islas Canarias','Barcelona','Cadiz','Miami','Castilla-LaMancha'))
     + (SELECT COUNT(*) FROM oficina WHERE TRIM(region) IN ('Barcelona','Castilla-LaMancha','Fuenlabrada','Islas Canarias','Cadiz','Miami'));
-- @test ORI-CS-09 | Consistencia | region con granularidad mezclada en oficina (oficinas con EMEA/APAC, codigo de estado o distrito en region) | OBSERVACION | 6
SELECT COUNT(*) FROM oficina WHERE region IN ('EMEA','APAC','CA','MA','Chiyoda-Ku');

/* ---------------- 6. Razonabilidad (valores atipicos) ---------------- */
-- @test ORI-RZ-01 | Razonabilidad | DQ12 precio_unidad < 50% del precio de lista | DETECCION | 5
SELECT COUNT(*) FROM detalle_pedido d JOIN producto p ON p.ID_producto = d.ID_producto WHERE d.precio_unidad < 0.5 * p.precio_venta;
-- @detalle ORI-RZ-01
SELECT d.ID_detalle_pedido, d.ID_pedido, p.CodigoProducto, d.cantidad, d.precio_unidad, p.precio_venta AS precio_lista
FROM detalle_pedido d JOIN producto p ON p.ID_producto = d.ID_producto WHERE d.precio_unidad < 0.5 * p.precio_venta;
-- @test ORI-RZ-02 | Razonabilidad | producto con precio_proveedor = 0 (costo desconocido: margen 100% artificial) | OBSERVACION | 10
SELECT COUNT(*) FROM producto WHERE precio_proveedor = 0;
-- @test ORI-RZ-03 | Razonabilidad | producto con costo mayor al precio de venta (margen negativo) | CONTROL | 0
SELECT COUNT(*) FROM producto WHERE precio_proveedor > precio_venta;
-- @test ORI-RZ-04 | Razonabilidad | linea vendida por encima del precio de lista | OBSERVACION | 16
SELECT COUNT(*) FROM detalle_pedido d JOIN producto p ON p.ID_producto = d.ID_producto WHERE d.precio_unidad > p.precio_venta;
-- @test ORI-RZ-05 | Razonabilidad | entrega con mas de 30 dias de retraso sobre lo esperado | OBSERVACION | 3
SELECT COUNT(*) FROM pedido WHERE julianday(fecha_entrega) - julianday(fecha_esperada) > 30;
-- @test ORI-RZ-06 | Razonabilidad | nombre de producto repetido con codigos distintos (se identifica por codigo) | OBSERVACION | 41
SELECT COUNT(*) FROM (SELECT nombre FROM producto GROUP BY nombre HAVING COUNT(*) > 1);

/* ---------------- 7. Contrastes con los informes anteriores (EA1) ---------------- */
-- @test ORI-X-01 | Conciliacion EA1 | volumen del origen: 9+31+5+36+276+115+318+26 filas | CONTROL | 816
SELECT (SELECT COUNT(*) FROM oficina) + (SELECT COUNT(*) FROM empleado) + (SELECT COUNT(*) FROM Categoria_producto)
     + (SELECT COUNT(*) FROM cliente) + (SELECT COUNT(*) FROM producto) + (SELECT COUNT(*) FROM pedido)
     + (SELECT COUNT(*) FROM detalle_pedido) + (SELECT COUNT(*) FROM pago);
-- @test ORI-X-02 | Conciliacion EA3 | importe bruto del detalle (suma cantidad x precio) = 217.738 | CONTROL | 217738
SELECT SUM(cantidad * precio_unidad) FROM detalle_pedido;
-- @test ORI-X-03 | Conciliacion EA3 | total de pagos = 197.940 | CONTROL | 197940
SELECT SUM(total) FROM pago;
