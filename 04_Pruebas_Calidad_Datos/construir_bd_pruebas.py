#!/usr/bin/env python3
"""
construir_bd_pruebas.py
Construye la base SQLite sobre la que se ejecutan las pruebas de calidad:

  1. Origen  : carga 03_EA3_ETL_DataMart/scripts/01_Origen_CreacionJardineria.sql
               (T-SQL) en SQLite. Solo reescribe cada INSERT agregando la lista
               de columnas (el T-SQL original omite las columnas IDENTITY).
  2. ETL     : aplica sql/01_etl_staging_sqlite.sql y sql/02_etl_datamart_sqlite.sql
               (traduccion de los scripts 03-06 de EA3).
  3. EA1     : aplica sql/03_modelo_ea1_sqlite.sql (modelo estrella de EA1).

Uso:  python3 construir_bd_pruebas.py [ruta_salida.sqlite]
"""
import os
import re
import sqlite3
import sys

RAIZ = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(RAIZ)
ORIGEN_SQL = os.path.join(REPO, "03_EA3_ETL_DataMart", "scripts", "01_Origen_CreacionJardineria.sql")
SQL_DIR = os.path.join(RAIZ, "sql")

# Columnas (sin la columna IDENTITY) en el orden en que vienen los INSERT del script de origen.
COLUMNAS = {
    "oficina": "Descripcion, ciudad, pais, region, codigo_postal, telefono, linea_direccion1, linea_direccion2",
    "empleado": "nombre, apellido1, apellido2, extension, email, ID_oficina, ID_jefe, puesto",
    "Categoria_producto": "Desc_Categoria, descripcion_texto, descripcion_html, imagen",
    "cliente": ("nombre_cliente, nombre_contacto, apellido_contacto, telefono, fax, linea_direccion1, "
                "linea_direccion2, ciudad, region, pais, codigo_postal, ID_empleado_rep_ventas, limite_credito"),
    "pedido": "fecha_pedido, fecha_esperada, fecha_entrega, estado, comentarios, ID_cliente",
    "producto": ("CodigoProducto, nombre, Categoria, dimensiones, proveedor, descripcion, "
                 "cantidad_en_stock, precio_venta, precio_proveedor"),
    "detalle_pedido": "ID_pedido, ID_producto, cantidad, precio_unidad, numero_linea",
    "pago": "ID_cliente, forma_pago, id_transaccion, fecha_pago, total",
}
INSERT_RE = re.compile(r"^INSERT INTO (\w+) VALUES", re.IGNORECASE)


def leer(ruta):
    with open(ruta, encoding="utf-8-sig") as f:
        return f.read()


def cargar_origen(con):
    """Carga los INSERT del script T-SQL de origen. Devuelve {tabla: n_inserts}."""
    con.executescript(leer(os.path.join(SQL_DIR, "00_origen_esquema_sqlite.sql")))
    cont = {}
    # Cada INSERT esta en una sola linea (verificado: 816 sentencias, una por linea).
    for linea in leer(ORIGEN_SQL).splitlines():
        m = INSERT_RE.match(linea.strip())
        if not m:
            continue
        tabla = m.group(1)
        sentencia = linea.strip().replace(
            f"INSERT INTO {tabla} VALUES", f"INSERT INTO {tabla} ({COLUMNAS[tabla]}) VALUES", 1)
        con.execute(sentencia)
        cont[tabla] = cont.get(tabla, 0) + 1
    con.commit()
    return cont


def construir(ruta_salida):
    if os.path.exists(ruta_salida):
        os.remove(ruta_salida)
    con = sqlite3.connect(ruta_salida)
    cont = cargar_origen(con)
    con.executescript(leer(os.path.join(SQL_DIR, "01_etl_staging_sqlite.sql")))
    con.execute("PRAGMA foreign_keys = ON")
    con.executescript(leer(os.path.join(SQL_DIR, "02_etl_datamart_sqlite.sql")))
    con.executescript(leer(os.path.join(SQL_DIR, "03_modelo_ea1_sqlite.sql")))
    con.commit()
    violaciones = con.execute("PRAGMA foreign_key_check").fetchall()
    con.close()
    return cont, violaciones


if __name__ == "__main__":
    salida = sys.argv[1] if len(sys.argv) > 1 else os.path.join(RAIZ, "jardineria_pruebas.sqlite")
    cont, viol = construir(salida)
    print("INSERT cargados por tabla:", cont, "| total =", sum(cont.values()))
    print("Violaciones de llaves foraneas en el data mart:", len(viol))
    print("BD creada en", salida)
