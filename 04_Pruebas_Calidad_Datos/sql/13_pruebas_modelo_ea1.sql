/* =====================================================================
   SUITE MODELO ESTRELLA EA1 (jardineria_dm: fact_ventas + 4 dimensiones)
   Reproduce las cifras que el informe EA1 presenta en las Tablas 9 y 10 y
   verifica la integridad del modelo (tablas con prefijo ea1_).
   Nota: EA1 suma las 318 lineas del origen, incluidos los pedidos rechazados
   y la linea duplicada del pedido 101; EA3 corrige ambas cosas (317 lineas).
   ===================================================================== */
-- @test EA1-VO-01 | Conciliacion | fact_ventas EA1 = 318 lineas de detalle (Tabla 8) | CONTROL | 318
SELECT COUNT(*) FROM ea1_fact_ventas;
-- @test EA1-VO-02 | Conciliacion | dim_tiempo EA1 = 1.371 dias del 2006-01-17 al 2009-10-18 (Tabla 3) | CONTROL | 1371
SELECT COUNT(*) FROM ea1_dim_tiempo;
-- @test EA1-VO-03 | Conciliacion | dim_producto 276, dim_cliente 36, dim_empleado 31 (Tabla 3) | CONTROL | 343
SELECT (SELECT COUNT(*) FROM ea1_dim_producto) + (SELECT COUNT(*) FROM ea1_dim_cliente) + (SELECT COUNT(*) FROM ea1_dim_empleado);
-- @test EA1-RI-01 | Integridad referencial | ninguna linea de ea1_fact_ventas queda sin sus 4 dimensiones | CONTROL | 0
SELECT COUNT(*) FROM ea1_fact_ventas f
  LEFT JOIN ea1_dim_tiempo t ON t.id_tiempo = f.id_tiempo LEFT JOIN ea1_dim_producto p ON p.id_producto = f.id_producto
  LEFT JOIN ea1_dim_cliente c ON c.id_cliente = f.id_cliente LEFT JOIN ea1_dim_empleado e ON e.id_empleado = f.id_empleado
WHERE t.id_tiempo IS NULL OR p.id_producto IS NULL OR c.id_cliente IS NULL OR e.id_empleado IS NULL;
-- @test EA1-ME-01 | Exactitud | total_venta <> cantidad x precio_unidad | CONTROL | 0
SELECT COUNT(*) FROM ea1_fact_ventas WHERE total_venta <> cantidad * precio_unidad;
-- @test EA1-ME-02 | Conciliacion | total de ventas del modelo = suma bruta del origen (217.738) | CONTROL | 217738
SELECT SUM(total_venta) FROM ea1_fact_ventas;
-- @test EA1-R1-01 | Respuesta EA1 | producto mas vendido: unidades de Thymus Vulgaris AR-009 = 961 | CONTROL | 961
SELECT SUM(f.cantidad) FROM ea1_fact_ventas f JOIN ea1_dim_producto p ON p.id_producto = f.id_producto WHERE p.codigo_producto = 'AR-009';
-- @test EA1-R1-02 | Respuesta EA1 | el producto mas vendido por unidades es AR-009 (1 = si) | CONTROL | 1
SELECT (SELECT p.codigo_producto FROM ea1_fact_ventas f JOIN ea1_dim_producto p ON p.id_producto = f.id_producto
        GROUP BY p.codigo_producto ORDER BY SUM(f.cantidad) DESC LIMIT 1) = 'AR-009';
-- @test EA1-R1-03 | Respuesta EA1 | segundo producto por unidades = 455 (Thymus Citriodra) | CONTROL | 455
SELECT SUM(f.cantidad) FROM ea1_fact_ventas f JOIN ea1_dim_producto p ON p.id_producto = f.id_producto
GROUP BY p.codigo_producto ORDER BY SUM(f.cantidad) DESC LIMIT 1 OFFSET 1;
-- @test EA1-R2-01 | Respuesta EA1 | categoria con mas productos = Ornamentales con 154 | CONTROL | 154
SELECT COUNT(*) FROM ea1_dim_producto WHERE nombre_categoria = 'Ornamentales';
-- @test EA1-R2-02 | Respuesta EA1 | Ornamentales es la categoria con mas productos (1 = si; Frutales 108 le sigue) | CONTROL | 1
SELECT (SELECT nombre_categoria FROM ea1_dim_producto GROUP BY nombre_categoria ORDER BY COUNT(*) DESC LIMIT 1) = 'Ornamentales'
   AND (SELECT COUNT(*) FROM ea1_dim_producto WHERE nombre_categoria = 'Frutales') = 108;
-- @test EA1-R3-01 | Respuesta EA1 | importe 2008 = 118.558 | CONTROL | 118558
SELECT SUM(f.total_venta) FROM ea1_fact_ventas f JOIN ea1_dim_tiempo t ON t.id_tiempo = f.id_tiempo WHERE t.anio = 2008;
-- @test EA1-R3-02 | Respuesta EA1 | importe 2009 = 85.016 | CONTROL | 85016
SELECT SUM(f.total_venta) FROM ea1_fact_ventas f JOIN ea1_dim_tiempo t ON t.id_tiempo = f.id_tiempo WHERE t.anio = 2009;
-- @test EA1-R3-03 | Respuesta EA1 | importes 2006 + 2007 = 2.227 + 11.937 (Tabla 10) | CONTROL | 14164
SELECT SUM(f.total_venta) FROM ea1_fact_ventas f JOIN ea1_dim_tiempo t ON t.id_tiempo = f.id_tiempo WHERE t.anio IN (2006, 2007);
-- @test EA1-R3-04 | Respuesta EA1 | 2009 tiene mas pedidos (64) y unidades (5.136) que 2008 (30 y 2.576) | CONTROL | 1
SELECT (SELECT COUNT(DISTINCT f.id_pedido) FROM ea1_fact_ventas f JOIN ea1_dim_tiempo t ON t.id_tiempo = f.id_tiempo WHERE t.anio = 2009) = 64
   AND (SELECT SUM(f.cantidad) FROM ea1_fact_ventas f JOIN ea1_dim_tiempo t ON t.id_tiempo = f.id_tiempo WHERE t.anio = 2009) = 5136
   AND (SELECT COUNT(DISTINCT f.id_pedido) FROM ea1_fact_ventas f JOIN ea1_dim_tiempo t ON t.id_tiempo = f.id_tiempo WHERE t.anio = 2008) = 30
   AND (SELECT SUM(f.cantidad) FROM ea1_fact_ventas f JOIN ea1_dim_tiempo t ON t.id_tiempo = f.id_tiempo WHERE t.anio = 2008) = 2576;
-- @test EA1-R3-05 | Respuesta EA1 | sin pedidos rechazados, 2008 sigue primero con 96.535 | CONTROL | 96535
SELECT SUM(f.total_venta) FROM ea1_fact_ventas f JOIN ea1_dim_tiempo t ON t.id_tiempo = f.id_tiempo WHERE t.anio = 2008 AND f.estado_pedido <> 'Rechazado';
