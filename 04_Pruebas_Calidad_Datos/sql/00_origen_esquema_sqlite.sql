/* =====================================================================
   00_origen_esquema_sqlite.sql
   Esquema de la base de origen 'jardineria' (version EA3, la misma sobre
   la que se diseño el modelo estrella de EA1) traducido a SQLite para poder
   ejecutar las pruebas de calidad sin una instancia de SQL Server.

   - Las columnas IDENTITY pasan a INTEGER PRIMARY KEY AUTOINCREMENT.
   - Las llaves foraneas NO se declaran a proposito: las pruebas de
     integridad referencial las verifican con consultas, igual que haria
     un control de calidad sobre un origen que no las hiciera cumplir.
   - Los datos se cargan desde 03_EA3_ETL_DataMart/scripts/01_Origen_CreacionJardineria.sql
     (el runner reescribe cada INSERT con su lista de columnas).
   ===================================================================== */
CREATE TABLE oficina (
  ID_oficina INTEGER PRIMARY KEY AUTOINCREMENT,
  Descripcion VARCHAR(10) NOT NULL, ciudad VARCHAR(30) NOT NULL, pais VARCHAR(50) NOT NULL,
  region VARCHAR(50), codigo_postal VARCHAR(10) NOT NULL, telefono VARCHAR(20) NOT NULL,
  linea_direccion1 VARCHAR(50) NOT NULL, linea_direccion2 VARCHAR(50));

CREATE TABLE empleado (
  ID_empleado INTEGER PRIMARY KEY AUTOINCREMENT,
  nombre VARCHAR(50) NOT NULL, apellido1 VARCHAR(50) NOT NULL, apellido2 VARCHAR(50),
  extension VARCHAR(10) NOT NULL, email VARCHAR(100) NOT NULL,
  ID_oficina INTEGER NOT NULL, ID_jefe INTEGER, puesto VARCHAR(50));

CREATE TABLE Categoria_producto (
  Id_Categoria INTEGER PRIMARY KEY AUTOINCREMENT,
  Desc_Categoria VARCHAR(50) NOT NULL, descripcion_texto TEXT, descripcion_html TEXT, imagen VARCHAR(256));

CREATE TABLE cliente (
  ID_cliente INTEGER PRIMARY KEY AUTOINCREMENT,
  nombre_cliente VARCHAR(50) NOT NULL, nombre_contacto VARCHAR(30), apellido_contacto VARCHAR(30),
  telefono VARCHAR(15) NOT NULL, fax VARCHAR(15) NOT NULL,
  linea_direccion1 VARCHAR(50) NOT NULL, linea_direccion2 VARCHAR(50),
  ciudad VARCHAR(50) NOT NULL, region VARCHAR(50), pais VARCHAR(50), codigo_postal VARCHAR(10),
  ID_empleado_rep_ventas INTEGER, limite_credito NUMERIC(15,2));

CREATE TABLE pedido (
  ID_pedido INTEGER PRIMARY KEY AUTOINCREMENT,
  fecha_pedido DATE NOT NULL, fecha_esperada DATE NOT NULL, fecha_entrega DATE,
  estado VARCHAR(15) NOT NULL, comentarios TEXT, ID_cliente INTEGER NOT NULL);

CREATE TABLE producto (
  ID_producto INTEGER PRIMARY KEY AUTOINCREMENT,
  CodigoProducto VARCHAR(15) NOT NULL, nombre VARCHAR(70) NOT NULL, Categoria INTEGER NOT NULL,
  dimensiones VARCHAR(25), proveedor VARCHAR(50), descripcion TEXT,
  cantidad_en_stock SMALLINT NOT NULL, precio_venta NUMERIC(15,2) NOT NULL, precio_proveedor NUMERIC(15,2));

CREATE TABLE detalle_pedido (
  ID_detalle_pedido INTEGER PRIMARY KEY AUTOINCREMENT,
  ID_pedido INTEGER NOT NULL, ID_producto INTEGER NOT NULL, cantidad INTEGER NOT NULL,
  precio_unidad NUMERIC(15,2) NOT NULL, numero_linea SMALLINT NOT NULL);

CREATE TABLE pago (
  ID_pago INTEGER PRIMARY KEY AUTOINCREMENT,
  ID_cliente INTEGER NOT NULL, forma_pago VARCHAR(40) NOT NULL, id_transaccion VARCHAR(50) NOT NULL,
  fecha_pago DATE NOT NULL, total NUMERIC(15,2) NOT NULL);
