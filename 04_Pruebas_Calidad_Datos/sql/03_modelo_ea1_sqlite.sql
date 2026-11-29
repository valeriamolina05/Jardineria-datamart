/* =====================================================================
   03_modelo_ea1_sqlite.sql
   Modelo estrella de EA1 (jardineria_dm) traducido a SQLite y cargado
   directamente desde el origen, tal como lo hace el Anexo A del informe
   (01_EA1_Modelo_Estrella/sql/01_modelo_estrella_jardineria_dm.sql).
   Las tablas llevan el prefijo ea1_ para convivir con el data mart de EA3.
   ===================================================================== */
CREATE TABLE ea1_dim_tiempo (
  id_tiempo INTEGER PRIMARY KEY, fecha DATE NOT NULL, anio INT NOT NULL, semestre INT NOT NULL, trimestre INT NOT NULL,
  mes INT NOT NULL, nombre_mes TEXT NOT NULL, dia INT NOT NULL, dia_semana TEXT NOT NULL);
CREATE TABLE ea1_dim_producto (
  id_producto INTEGER PRIMARY KEY AUTOINCREMENT, id_producto_origen INT NOT NULL UNIQUE, codigo_producto TEXT NOT NULL,
  nombre_producto TEXT NOT NULL, id_categoria_origen INT NOT NULL, nombre_categoria TEXT NOT NULL,
  descripcion_categoria TEXT, dimensiones TEXT, proveedor TEXT, precio_venta NUMERIC NOT NULL, precio_proveedor NUMERIC);
CREATE TABLE ea1_dim_cliente (
  id_cliente INTEGER PRIMARY KEY AUTOINCREMENT, id_cliente_origen INT NOT NULL UNIQUE, nombre_cliente TEXT NOT NULL,
  nombre_contacto TEXT, apellido_contacto TEXT, ciudad TEXT NOT NULL, region TEXT, pais TEXT, codigo_postal TEXT,
  limite_credito NUMERIC);
CREATE TABLE ea1_dim_empleado (
  id_empleado INTEGER PRIMARY KEY AUTOINCREMENT, id_empleado_origen INT NOT NULL UNIQUE, nombre_completo TEXT NOT NULL,
  puesto TEXT, codigo_oficina TEXT NOT NULL, ciudad_oficina TEXT NOT NULL, pais_oficina TEXT NOT NULL);
CREATE TABLE ea1_fact_ventas (
  id_venta INTEGER PRIMARY KEY AUTOINCREMENT,
  id_tiempo INT NOT NULL REFERENCES ea1_dim_tiempo(id_tiempo),
  id_producto INT NOT NULL REFERENCES ea1_dim_producto(id_producto),
  id_cliente INT NOT NULL REFERENCES ea1_dim_cliente(id_cliente),
  id_empleado INT NOT NULL REFERENCES ea1_dim_empleado(id_empleado),
  id_pedido INT NOT NULL, id_detalle_pedido INT NOT NULL UNIQUE, numero_linea INT NOT NULL,
  estado_pedido TEXT NOT NULL, cantidad INT NOT NULL CHECK (cantidad > 0),
  precio_unidad NUMERIC NOT NULL, total_venta NUMERIC NOT NULL);

WITH RECURSIVE fechas(f) AS (
  SELECT (SELECT MIN(fecha_pedido) FROM pedido)
  UNION ALL SELECT date(f, '+1 day') FROM fechas WHERE f < (SELECT MAX(fecha_pedido) FROM pedido))
INSERT INTO ea1_dim_tiempo
SELECT CAST(strftime('%Y%m%d', f) AS INT), f, CAST(strftime('%Y', f) AS INT),
       CASE WHEN CAST(strftime('%m', f) AS INT) <= 6 THEN 1 ELSE 2 END,
       (CAST(strftime('%m', f) AS INT) + 2) / 3, CAST(strftime('%m', f) AS INT),
       CASE CAST(strftime('%m', f) AS INT) WHEN 1 THEN 'Enero' WHEN 2 THEN 'Febrero' WHEN 3 THEN 'Marzo' WHEN 4 THEN 'Abril'
         WHEN 5 THEN 'Mayo' WHEN 6 THEN 'Junio' WHEN 7 THEN 'Julio' WHEN 8 THEN 'Agosto' WHEN 9 THEN 'Septiembre'
         WHEN 10 THEN 'Octubre' WHEN 11 THEN 'Noviembre' ELSE 'Diciembre' END,
       CAST(strftime('%d', f) AS INT),
       CASE strftime('%w', f) WHEN '0' THEN 'Domingo' WHEN '1' THEN 'Lunes' WHEN '2' THEN 'Martes' WHEN '3' THEN 'Miercoles'
         WHEN '4' THEN 'Jueves' WHEN '5' THEN 'Viernes' ELSE 'Sabado' END
FROM fechas;

INSERT INTO ea1_dim_producto (id_producto_origen, codigo_producto, nombre_producto, id_categoria_origen, nombre_categoria,
       descripcion_categoria, dimensiones, proveedor, precio_venta, precio_proveedor)
SELECT p.ID_producto, p.CodigoProducto, p.nombre, c.Id_Categoria, c.Desc_Categoria, substr(c.descripcion_texto, 1, 255),
       p.dimensiones, p.proveedor, p.precio_venta, p.precio_proveedor
FROM producto p JOIN Categoria_producto c ON c.Id_Categoria = p.Categoria;

INSERT INTO ea1_dim_cliente (id_cliente_origen, nombre_cliente, nombre_contacto, apellido_contacto, ciudad, region, pais,
       codigo_postal, limite_credito)
SELECT ID_cliente, nombre_cliente, nombre_contacto, apellido_contacto, ciudad, region, pais, codigo_postal, limite_credito
FROM cliente;

INSERT INTO ea1_dim_empleado (id_empleado_origen, nombre_completo, puesto, codigo_oficina, ciudad_oficina, pais_oficina)
SELECT e.ID_empleado, concat_ws(' ', e.nombre, e.apellido1, NULLIF(e.apellido2, '')), e.puesto, o.Descripcion, o.ciudad, o.pais
FROM empleado e JOIN oficina o ON o.ID_oficina = e.ID_oficina;

INSERT INTO ea1_fact_ventas (id_tiempo, id_producto, id_cliente, id_empleado, id_pedido, id_detalle_pedido, numero_linea,
       estado_pedido, cantidad, precio_unidad, total_venta)
SELECT CAST(strftime('%Y%m%d', pe.fecha_pedido) AS INT), dp.id_producto, dc.id_cliente, de.id_empleado,
       pe.ID_pedido, d.ID_detalle_pedido, d.numero_linea, pe.estado, d.cantidad, d.precio_unidad, d.cantidad * d.precio_unidad
FROM detalle_pedido d
JOIN pedido pe  ON pe.ID_pedido = d.ID_pedido
JOIN cliente cl ON cl.ID_cliente = pe.ID_cliente
JOIN ea1_dim_producto dp ON dp.id_producto_origen = d.ID_producto
JOIN ea1_dim_cliente  dc ON dc.id_cliente_origen  = pe.ID_cliente
JOIN ea1_dim_empleado de ON de.id_empleado_origen = cl.ID_empleado_rep_ventas;
