#!/usr/bin/env python3
"""
ejecutar_pruebas_calidad.py
Ejecuta la bateria de pruebas de calidad de datos del repositorio Jardineria
(EA1 modelo estrella, EA2 staging, EA3 ETL + data mart) y escribe:

    resultados/resultados_pruebas.csv      una fila por prueba (antes y despues de correcciones)
    resultados/detalle_anomalias.csv       los registros concretos afectados (pruebas con @detalle)
    resultados/resumen_por_dimension.csv   conteo de pruebas por dimension de calidad
    resultados/INFORME_resultados.md       resumen legible de la corrida

Uso:   python3 ejecutar_pruebas_calidad.py
Salida: codigo 0 si no hay pruebas en estado FALLA; 1 en caso contrario.
Requiere solo la biblioteca estandar de Python 3 y SQLite >= 3.44 (concat_ws).

Estados posibles de cada prueba
  OK                  CONTROL que se cumple tal como se entrego el dato.
  CORREGIDO           CONTROL que fallaba y pasa despues de aplicar correcciones/.
  DETECTADO           DETECCION: el conteo independiente coincide con la anomalia documentada.
  HALLAZGO CONFIRMADO HALLAZGO: anomalia nueva (no documentada en EA1-EA3) cuyo conteo coincide.
  OBSERVADO           OBSERVACION: caracteristica del dato que no se corrige; el conteo coincide.
  FALLA               el resultado no coincide con el esperado.
"""
import csv
import datetime
import os
import re
import shutil
import sqlite3
import sys
import tempfile

RAIZ = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(RAIZ)
SQL_DIR = os.path.join(RAIZ, "sql")
COR_DIR = os.path.join(RAIZ, "correcciones")
OUT_DIR = os.path.join(RAIZ, "resultados")
EA2_DIR = os.path.join(REPO, "02_EA2_Staging", "respaldos")
EA3_RES = os.path.join(REPO, "03_EA3_ETL_DataMart", "resultados")

sys.path.insert(0, RAIZ)
import construir_bd_pruebas as cbd  # noqa: E402

TOL = 0.005
HEADER_RE = re.compile(r"^--\s*@test\s+(.+)$")
DETALLE_RE = re.compile(r"^--\s*@detalle\s+(\S+)\s*$")


# ----------------------------------------------------------------------------- lectura de suites
def leer_suite(ruta):
    """Devuelve (pruebas, detalles). Cada prueba: dict(id, dimension, descripcion, tipo, esperado, sql)."""
    pruebas, detalles = [], {}
    actual, buf, modo = None, [], None
    with open(ruta, encoding="utf-8") as f:
        lineas = f.read().splitlines()
    for linea in lineas:
        s = linea.strip()
        m, d = HEADER_RE.match(s), DETALLE_RE.match(s)
        if m or d:
            if actual is not None:
                _cerrar(actual, buf, modo, pruebas, detalles)
            if m:
                partes = [p.strip() for p in m.group(1).split("|")]
                if len(partes) != 5:
                    raise ValueError(f"Encabezado @test mal formado en {ruta}: {s}")
                actual = dict(id=partes[0], dimension=partes[1], descripcion=partes[2],
                              tipo=partes[3].upper(), esperado=float(partes[4]))
                modo = "test"
            else:
                actual, modo = d.group(1), "detalle"
            buf = []
        elif actual is not None:
            if s.startswith("--") or s.startswith("/*") or s.startswith("*"):
                continue
            buf.append(linea)
    if actual is not None:
        _cerrar(actual, buf, modo, pruebas, detalles)
    return pruebas, detalles


def _cerrar(actual, buf, modo, pruebas, detalles):
    sql = "\n".join(buf).strip().rstrip(";")
    if modo == "test":
        actual["sql"] = sql
        pruebas.append(actual)
    else:
        detalles[actual] = sql


# ----------------------------------------------------------------------------- bases de datos
def abrir_ea3(tmp, con_correcciones):
    ruta = os.path.join(tmp, "ea3_despues.sqlite" if con_correcciones else "ea3_antes.sqlite")
    cbd.construir(ruta)
    con = sqlite3.connect(ruta)
    if con_correcciones:
        with open(os.path.join(COR_DIR, "01_corregir_numero_linea_sqlite.sql"), encoding="utf-8") as f:
            con.executescript(f.read())
        con.commit()
    return con


def abrir_ea2(tmp, con_correcciones):
    sufijo = "despues" if con_correcciones else "antes"
    org = os.path.join(tmp, f"ea2_jardineria_{sufijo}.sqlite")
    stg = os.path.join(tmp, f"ea2_staging_{sufijo}.sqlite")
    shutil.copy(os.path.join(EA2_DIR, "jardineria_BK.sqlite"), org)
    shutil.copy(os.path.join(EA2_DIR, "staging_BK.sqlite"), stg)
    con = sqlite3.connect(org)
    con.execute("ATTACH DATABASE ? AS stg", (stg,))
    if con_correcciones:
        with open(os.path.join(COR_DIR, "01_corregir_numero_linea_ea2_sqlite.sql"), encoding="utf-8") as f:
            con.executescript(f.read())
        con.commit()
    return con


def escalar(con, sql):
    fila = con.execute(sql).fetchone()
    return None if fila is None else fila[0]


def iguales(obtenido, esperado):
    if obtenido is None:
        return False
    return abs(float(obtenido) - float(esperado)) <= TOL


# ----------------------------------------------------------------------------- evidencias EA3 (CSV de SQL Server)
def leer_csv(nombre):
    with open(os.path.join(EA3_RES, nombre), encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def evidencias_ea3(con):
    """Contrasta lo que SQL Server produjo (CSV de EA3) contra lo recalculado aqui. Devuelve filas de resultado."""
    filas = []

    def agregar(id_, dim, desc, esperado, obtenido):
        ok = iguales(obtenido, esperado)
        filas.append(dict(id=id_, suite="EVIDENCIAS_EA3", dimension=dim, descripcion=desc, tipo="CONTROL",
                          esperado=esperado, antes=obtenido, despues=obtenido,
                          estado="OK" if ok else "FALLA"))

    # 1) dq_incidencias.csv: conteo por regla y conjunto de ids afectados
    dq = leer_csv("dq_incidencias.csv")
    por_regla = {}
    for r in dq:
        por_regla.setdefault(r["regla"], []).append(r)
    recalculo = {
        "DQ01": "SELECT COUNT(*) FROM cliente c WHERE EXISTS (SELECT 1 FROM cliente d WHERE d.ID_cliente<c.ID_cliente AND UPPER(TRIM(d.nombre_cliente))=UPPER(TRIM(c.nombre_cliente)) AND TRIM(d.telefono)=TRIM(c.telefono) AND UPPER(TRIM(d.ciudad))=UPPER(TRIM(c.ciudad)))",
        "DQ02": "SELECT COUNT(*) FROM detalle_pedido d WHERE EXISTS (SELECT 1 FROM detalle_pedido e WHERE e.ID_detalle_pedido<d.ID_detalle_pedido AND e.ID_pedido=d.ID_pedido AND e.ID_producto=d.ID_producto AND e.cantidad=d.cantidad AND e.precio_unidad=d.precio_unidad AND e.numero_linea=d.numero_linea)",
        "DQ03": "SELECT COUNT(*) FROM pedido WHERE estado='Entregado' AND fecha_entrega IS NULL",
        "DQ04": "SELECT COUNT(*) FROM pedido WHERE fecha_esperada<fecha_pedido",
        "DQ05": "SELECT COUNT(*) FROM pedido WHERE estado='Entregado' AND fecha_entrega<fecha_pedido",
        "DQ06": "SELECT COUNT(*) FROM pedido WHERE fecha_entrega IS NOT NULL AND estado<>'Entregado'",
        "DQ07": "SELECT (SELECT COUNT(*) FROM cliente WHERE instr(concat_ws('|',nombre_cliente,nombre_contacto,apellido_contacto,linea_direccion1,linea_direccion2,ciudad),'Ã')>0 OR instr(concat_ws('|',nombre_cliente,nombre_contacto,apellido_contacto,linea_direccion1,linea_direccion2,ciudad),'Â')>0)+(SELECT COUNT(*) FROM producto WHERE instr(concat_ws('|',nombre,proveedor),'Ã')>0 OR instr(concat_ws('|',nombre,proveedor),'Â')>0)",
        "DQ08": "SELECT (SELECT COUNT(*) FROM cliente WHERE pais NOT IN ('España','Estados Unidos','Francia','Reino Unido','Australia','Japón'))+(SELECT COUNT(*) FROM oficina WHERE pais NOT IN ('España','Estados Unidos','Francia','Reino Unido','Australia','Japón'))",
        "DQ09": "SELECT (SELECT COUNT(*) FROM cliente WHERE region IS NULL OR TRIM(region) IN ('','Fuenlabrada','Islas Canarias','Barcelona','Cadiz','Miami','Castilla-LaMancha'))+(SELECT COUNT(*) FROM oficina WHERE TRIM(region) IN ('Barcelona','Castilla-LaMancha','Fuenlabrada','Islas Canarias','Cadiz','Miami'))",
        "DQ10": "SELECT COUNT(*) FROM producto WHERE length(nombre)<>length(TRIM(nombre)) OR length(proveedor)<>length(TRIM(proveedor)) OR length(CodigoProducto)<>length(TRIM(CodigoProducto))",
        "DQ11": "SELECT (SELECT COUNT(*) FROM oficina WHERE linea_direccion2 IS NOT NULL AND TRIM(linea_direccion2)='')+(SELECT COUNT(*) FROM producto WHERE dimensiones IS NOT NULL AND TRIM(dimensiones)='')",
        "DQ12": "SELECT COUNT(*) FROM detalle_pedido d JOIN producto p ON p.ID_producto=d.ID_producto WHERE d.precio_unidad<0.5*p.precio_venta",
        "DQ13": "SELECT COUNT(*) FROM producto WHERE instr(nombre, char(92)||'\"')>0",
    }
    for regla in sorted(recalculo):
        agregar(f"EVI-{regla}", "Evidencia dq_incidencias.csv",
                f"{regla}: casos registrados por SQL Server en dq_incidencias.csv = casos recalculados en SQLite",
                len(por_regla.get(regla, [])), escalar(con, recalculo[regla]))
    # ids exactos para las reglas por registro
    ids_sql = {
        "DQ03": "SELECT ID_pedido FROM pedido WHERE estado='Entregado' AND fecha_entrega IS NULL",
        "DQ04": "SELECT ID_pedido FROM pedido WHERE fecha_esperada<fecha_pedido",
        "DQ05": "SELECT ID_pedido FROM pedido WHERE estado='Entregado' AND fecha_entrega<fecha_pedido",
        "DQ06": "SELECT ID_pedido FROM pedido WHERE fecha_entrega IS NOT NULL AND estado<>'Entregado'",
        "DQ12": "SELECT d.ID_detalle_pedido FROM detalle_pedido d JOIN producto p ON p.ID_producto=d.ID_producto WHERE d.precio_unidad<0.5*p.precio_venta",
    }
    for regla, sql in ids_sql.items():
        mios = {str(r[0]) for r in con.execute(sql)}
        suyos = {r["id_registro"] for r in por_regla.get(regla, [])}
        agregar(f"EVI-{regla}-IDS", "Evidencia dq_incidencias.csv",
                f"{regla}: los ids de registros afectados coinciden exactamente (diferencia simetrica)",
                0, len(mios ^ suyos))
    total_dq = len(dq)
    agregar("EVI-DQ-TOTAL", "Evidencia dq_incidencias.csv", "total de incidencias registradas por EA3 = 211", 211, total_dq)

    # 2) etl_log.csv: filas destino contra recalculo
    destino = {
        ("EXTRACCION", "oficina"): "SELECT COUNT(*) FROM stg_oficina",
        ("EXTRACCION", "empleado"): "SELECT COUNT(*) FROM stg_empleado",
        ("EXTRACCION", "Categoria_producto"): "SELECT COUNT(*) FROM stg_categoria_producto",
        ("EXTRACCION", "cliente"): "SELECT COUNT(*) FROM stg_cliente",
        ("EXTRACCION", "producto"): "SELECT COUNT(*) FROM stg_producto",
        ("EXTRACCION", "pedido"): "SELECT COUNT(*) FROM stg_pedido",
        ("EXTRACCION", "detalle_pedido"): "SELECT COUNT(*) FROM stg_detalle_pedido",
        ("EXTRACCION", "pago"): "SELECT COUNT(*) FROM stg_pago",
        ("EXTRACCION", "importe detalle_pedido (suma cantidad*precio)"): "SELECT SUM(cantidad*precio_unidad) FROM stg_detalle_pedido",
        ("EXTRACCION", "importe pago (suma total)"): "SELECT SUM(total) FROM stg_pago",
        ("TRANSFORMACION", "oficina -> trf_oficina"): "SELECT COUNT(*) FROM trf_oficina",
        ("TRANSFORMACION", "empleado -> trf_empleado"): "SELECT COUNT(*) FROM trf_empleado",
        ("TRANSFORMACION", "cliente -> trf_cliente (todos los ids)"): "SELECT COUNT(*) FROM trf_cliente",
        ("TRANSFORMACION", "producto -> trf_producto"): "SELECT COUNT(*) FROM trf_producto",
        ("TRANSFORMACION", "pedido -> trf_pedido"): "SELECT COUNT(*) FROM trf_pedido",
        ("TRANSFORMACION", "detalle_pedido -> trf_detalle (menos duplicados DQ02)"): "SELECT COUNT(*) FROM trf_detalle",
        ("TRANSFORMACION", "pago -> trf_pago"): "SELECT COUNT(*) FROM trf_pago",
        ("CARGA", "dim_cliente"): "SELECT COUNT(*) FROM dim_cliente",
        ("CARGA", "dim_producto"): "SELECT COUNT(*) FROM dim_producto",
        ("CARGA", "dim_empleado"): "SELECT COUNT(*) FROM dim_empleado",
        ("CARGA", "dim_estado_pedido"): "SELECT COUNT(*) FROM dim_estado_pedido",
        ("CARGA", "dim_tiempo (1461 dias + miembro -1)"): "SELECT COUNT(*) FROM dim_tiempo",
        ("CARGA", "fact_ventas"): "SELECT COUNT(*) FROM fact_ventas",
        ("CARGA", "fact_pagos"): "SELECT COUNT(*) FROM fact_pagos",
    }
    log = leer_csv("etl_log.csv")
    desajuste = 0
    sin_regla = 0
    for r in log:
        sql = destino.get((r["etapa"], r["tabla"]))
        if sql is None:
            sin_regla += 1
            continue
        if not iguales(escalar(con, sql), float(r["filas_destino"])):
            desajuste += 1
    agregar("EVI-LOG-01", "Evidencia etl_log.csv", f"filas_destino de las {len(log)} conciliaciones del etl_log coinciden con lo recalculado", 0, desajuste)
    agregar("EVI-LOG-02", "Evidencia etl_log.csv", "todas las filas del etl_log tienen una regla de recalculo (ninguna sin contrastar)", 0, sin_regla)
    agregar("EVI-LOG-03", "Evidencia etl_log.csv", "etapas del etl_log con resultado distinto de OK", 0, sum(1 for r in log if r["resultado"] != "OK"))

    # 3) validaciones.csv: valores 'obtenido' de los controles numericos
    val = {r["control"]: r for r in leer_csv("validaciones.csv")}
    recalc_val = {
        "Filas dim_cliente = clientes sin duplicados": "SELECT COUNT(*) FROM dim_cliente",
        "Filas dim_empleado = empleados del origen": "SELECT COUNT(*) FROM dim_empleado",
        "Filas dim_producto = productos del origen": "SELECT COUNT(*) FROM dim_producto",
        "Filas fact_pagos = pagos del origen": "SELECT COUNT(*) FROM fact_pagos",
        "Filas fact_ventas = lineas de pedido sin duplicados": "SELECT COUNT(*) FROM fact_ventas",
        "Importe pagos = origen": "SELECT SUM(total_pago) FROM fact_pagos",
        "Importe ventas = origen menos duplicados eliminados": "SELECT SUM(importe_venta) FROM fact_ventas",
        "Pedidos distintos en fact_ventas = pedidos con detalle en origen": "SELECT COUNT(DISTINCT id_pedido) FROM fact_ventas",
        "Unidades vendidas = origen menos duplicados": "SELECT SUM(cantidad) FROM fact_ventas",
        "importe_venta <> cantidad * precio_unidad": "SELECT COUNT(*) FROM fact_ventas WHERE importe_venta<>cantidad*precio_unidad",
        "margen_bruto <> importe - costo": "SELECT COUNT(*) FROM fact_ventas WHERE margen_bruto<>importe_venta-costo_total",
        "Cantidad o precio no positivos": "SELECT COUNT(*) FROM fact_ventas WHERE cantidad<=0 OR precio_unidad<=0",
        "Entrega anterior al pedido": "SELECT COUNT(*) FROM fact_ventas WHERE sk_tiempo_entrega<>-1 AND sk_tiempo_entrega<sk_tiempo_pedido",
        "fact_pagos sin dimension": "SELECT COUNT(*) FROM fact_pagos f LEFT JOIN dim_tiempo t ON t.sk_tiempo=f.sk_tiempo_pago LEFT JOIN dim_cliente c ON c.sk_cliente=f.sk_cliente WHERE t.sk_tiempo IS NULL OR c.sk_cliente IS NULL",
        "fact_ventas sin dim_cliente": "SELECT COUNT(*) FROM fact_ventas f LEFT JOIN dim_cliente d ON d.sk_cliente=f.sk_cliente WHERE d.sk_cliente IS NULL",
        "fact_ventas sin dim_producto": "SELECT COUNT(*) FROM fact_ventas f LEFT JOIN dim_producto d ON d.sk_producto=f.sk_producto WHERE d.sk_producto IS NULL",
        "fact_ventas sin dim_empleado": "SELECT COUNT(*) FROM fact_ventas f LEFT JOIN dim_empleado d ON d.sk_empleado=f.sk_empleado WHERE d.sk_empleado IS NULL",
    }
    desajuste, faltan = 0, 0
    for nombre, sql in recalc_val.items():
        if nombre not in val:
            faltan += 1
            continue
        if not iguales(escalar(con, sql), float(val[nombre]["obtenido"])):
            desajuste += 1
    agregar("EVI-VAL-01", "Evidencia validaciones.csv", f"{len(recalc_val)} valores 'obtenido' de validaciones.csv coinciden con lo recalculado", 0, desajuste)
    agregar("EVI-VAL-02", "Evidencia validaciones.csv", "controles de validaciones.csv con resultado distinto de OK (de 24)", 0, sum(1 for r in val.values() if r["resultado"] != "OK"))
    agregar("EVI-VAL-03", "Evidencia validaciones.csv", "controles recalculados que no existen en validaciones.csv (nombres cambiados)", 0, faltan)

    # 4) Consultas analiticas Q*.csv
    def comparar(id_, desc, archivo, sql, columnas, redondeo=2):
        esperado = [tuple(round(float(r[c]), redondeo) if _num(r[c]) else r[c] for c in columnas) for r in leer_csv(archivo)]
        obtenido = []
        for fila in con.execute(sql):
            obtenido.append(tuple(round(float(v), redondeo) if isinstance(v, (int, float)) else v for v in fila))
        agregar(id_, "Evidencia consultas Q*", desc, 0, 0 if esperado == obtenido else 1)

    comparar("EVI-Q01", "Q01 producto mas vendido: resultado recalculado = Q01_*.csv", "Q01_producto_mas_vendido_por_unidades.csv",
             """SELECT p.codigo_producto, p.nombre, SUM(f.cantidad), SUM(f.importe_venta), COUNT(DISTINCT f.id_pedido)
                FROM fact_ventas f JOIN dim_producto p ON p.sk_producto=f.sk_producto JOIN dim_estado_pedido e ON e.sk_estado_pedido=f.sk_estado_pedido
                WHERE e.es_venta_efectiva=1 GROUP BY p.codigo_producto, p.nombre ORDER BY 3 DESC, 4 DESC LIMIT 1""",
             ["codigo_producto", "producto", "unidades_vendidas", "importe_total", "pedidos"])
    comparar("EVI-Q03", "Q03 top 10 por importe: resultado recalculado = Q03_*.csv", "Q03_top_10_de_productos_por_importe_de_venta.csv",
             """SELECT p.codigo_producto, p.nombre, SUM(f.importe_venta), SUM(f.cantidad)
                FROM fact_ventas f JOIN dim_producto p ON p.sk_producto=f.sk_producto JOIN dim_estado_pedido e ON e.sk_estado_pedido=f.sk_estado_pedido
                WHERE e.es_venta_efectiva=1 GROUP BY p.codigo_producto, p.nombre ORDER BY 3 DESC, p.codigo_producto LIMIT 10""",
             ["codigo_producto", "producto", "importe_total", "unidades_vendidas"])
    comparar("EVI-Q05", "Q05 ventas por categoria (unidades e importe): recalculado = Q05_*.csv", "Q05_ventas_por_categoria_unidades_importe_pa.csv",
             """SELECT p.categoria, SUM(f.cantidad), SUM(f.importe_venta)
                FROM fact_ventas f JOIN dim_producto p ON p.sk_producto=f.sk_producto JOIN dim_estado_pedido e ON e.sk_estado_pedido=f.sk_estado_pedido
                WHERE e.es_venta_efectiva=1 GROUP BY p.categoria ORDER BY 3 DESC""",
             ["categoria", "unidades", "importe"])
    comparar("EVI-Q06", "Q06 evolucion anual de ventas: recalculado = Q06_*.csv", "Q06_evolucion_anual_de_ventas.csv",
             """SELECT t.anio, COUNT(DISTINCT f.id_pedido), SUM(f.cantidad), SUM(f.importe_venta)
                FROM fact_ventas f JOIN dim_tiempo t ON t.sk_tiempo=f.sk_tiempo_pedido JOIN dim_estado_pedido e ON e.sk_estado_pedido=f.sk_estado_pedido
                WHERE e.es_venta_efectiva=1 GROUP BY t.anio ORDER BY t.anio""",
             ["anio", "pedidos", "unidades", "importe"])
    comparar("EVI-Q08", "Q08 ventas por pais del cliente: recalculado = Q08_*.csv", "Q08_ventas_por_pais_del_cliente.csv",
             """SELECT c.pais, COUNT(DISTINCT c.sk_cliente), SUM(f.cantidad), SUM(f.importe_venta),
                       ROUND(100.0*SUM(f.importe_venta)/SUM(SUM(f.importe_venta)) OVER (),2)
                FROM fact_ventas f JOIN dim_cliente c ON c.sk_cliente=f.sk_cliente JOIN dim_estado_pedido e ON e.sk_estado_pedido=f.sk_estado_pedido
                WHERE e.es_venta_efectiva=1 GROUP BY c.pais ORDER BY 4 DESC""",
             ["pais", "clientes_con_compras", "unidades", "importe", "pct_importe"])
    comparar("EVI-Q11", "Q11 ventas por oficina: recalculado = Q11_*.csv", "Q11_ventas_por_oficina.csv",
             """SELECT em.ciudad_oficina, em.pais_oficina, SUM(f.importe_venta),
                       ROUND(100.0*SUM(f.importe_venta)/SUM(SUM(f.importe_venta)) OVER (),2)
                FROM fact_ventas f JOIN dim_empleado em ON em.sk_empleado=f.sk_empleado JOIN dim_estado_pedido e ON e.sk_estado_pedido=f.sk_estado_pedido
                WHERE e.es_venta_efectiva=1 GROUP BY em.ciudad_oficina, em.pais_oficina ORDER BY 3 DESC""",
             ["oficina", "pais", "importe", "pct_importe"])
    comparar("EVI-Q15", "Q15 pagos por forma de pago: recalculado = Q15_*.csv", "Q15_pagos_recibidos_por_forma_de_pago.csv",
             "SELECT forma_pago, COUNT(*), SUM(total_pago) FROM fact_pagos GROUP BY forma_pago ORDER BY 3 DESC",
             ["forma_pago", "pagos", "total"])
    return filas


def _num(s):
    try:
        float(s)
        return True
    except (TypeError, ValueError):
        return False


# ----------------------------------------------------------------------------- ejecucion
SUITES = [
    # (nombre, archivo, base)
    ("EA1_MODELO_ESTRELLA", "13_pruebas_modelo_ea1.sql", "ea3"),
    ("EA2_ORIGEN_STAGING", "20_pruebas_ea2_origen_staging.sql", "ea2"),
    ("EA3_ORIGEN", "10_pruebas_origen_ea3.sql", "ea3"),
    ("EA3_STAGING", "11_pruebas_staging_ea3.sql", "ea3"),
    ("EA3_DATAMART", "12_pruebas_datamart_ea3.sql", "ea3"),
]


def estado_de(tipo, esperado, antes, despues):
    ok_antes, ok_despues = iguales(antes, esperado), iguales(despues, esperado)
    if tipo == "CONTROL":
        if ok_antes and ok_despues:
            return "OK"
        if (not ok_antes) and ok_despues:
            return "CORREGIDO"
        return "FALLA"
    if ok_antes and ok_despues:
        return {"DETECCION": "DETECTADO", "HALLAZGO": "HALLAZGO CONFIRMADO", "OBSERVACION": "OBSERVADO"}.get(tipo, "FALLA")
    return "FALLA"


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="dq_jardineria_")
    try:
        bd = {
            ("ea3", False): abrir_ea3(tmp, False), ("ea3", True): abrir_ea3(tmp, True),
            ("ea2", False): abrir_ea2(tmp, False), ("ea2", True): abrir_ea2(tmp, True),
        }
        resultados, detalle_filas = [], []
        for suite, archivo, base in SUITES:
            pruebas, detalles = leer_suite(os.path.join(SQL_DIR, archivo))
            for p in pruebas:
                antes = escalar(bd[(base, False)], p["sql"])
                despues = escalar(bd[(base, True)], p["sql"])
                est = estado_de(p["tipo"], p["esperado"], antes, despues)
                resultados.append(dict(id=p["id"], suite=suite, dimension=p["dimension"], descripcion=p["descripcion"],
                                       tipo=p["tipo"], esperado=p["esperado"], antes=antes, despues=despues, estado=est))
                if p["id"] in detalles:
                    cur = bd[(base, False)].execute(detalles[p["id"]])
                    cols = [d[0] for d in cur.description]
                    for fila in cur.fetchall():
                        detalle_filas.append(dict(prueba=p["id"], suite=suite,
                                                  registro="; ".join(f"{c}={v}" for c, v in zip(cols, fila))))
        resultados.extend(evidencias_ea3(bd[("ea3", False)]))
        for con in bd.values():
            con.close()
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    escribir_salidas(resultados, detalle_filas)
    fallas = [r for r in resultados if r["estado"] == "FALLA"]
    print(f"Pruebas ejecutadas: {len(resultados)} | FALLAS: {len(fallas)}")
    for r in fallas:
        print(f"  FALLA {r['id']}: esperado={r['esperado']} antes={r['antes']} despues={r['despues']} :: {r['descripcion']}")
    return 1 if fallas else 0


def fmt(v):
    if v is None:
        return ""
    v = float(v)
    return str(int(v)) if v == int(v) else f"{v:.2f}"


def escribir_salidas(resultados, detalle_filas):
    with open(os.path.join(OUT_DIR, "resultados_pruebas.csv"), "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(["id", "suite", "dimension", "descripcion", "tipo", "esperado", "obtenido_antes_correccion", "obtenido_despues_correccion", "estado"])
        for r in resultados:
            w.writerow([r["id"], r["suite"], r["dimension"], r["descripcion"], r["tipo"], fmt(r["esperado"]), fmt(r["antes"]), fmt(r["despues"]), r["estado"]])
    with open(os.path.join(OUT_DIR, "detalle_anomalias.csv"), "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(["prueba", "suite", "registro_afectado"])
        for d in detalle_filas:
            w.writerow([d["prueba"], d["suite"], d["registro"]])
    dims = {}
    for r in resultados:
        d = dims.setdefault(r["dimension"], {"pruebas": 0, "OK": 0, "CORREGIDO": 0, "DETECTADO": 0, "HALLAZGO CONFIRMADO": 0, "OBSERVADO": 0, "FALLA": 0})
        d["pruebas"] += 1
        d[r["estado"]] += 1
    with open(os.path.join(OUT_DIR, "resumen_por_dimension.csv"), "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(["dimension", "pruebas", "OK", "CORREGIDO", "DETECTADO", "HALLAZGO CONFIRMADO", "OBSERVADO", "FALLA"])
        for k in sorted(dims):
            w.writerow([k] + [dims[k][c] for c in ["pruebas", "OK", "CORREGIDO", "DETECTADO", "HALLAZGO CONFIRMADO", "OBSERVADO", "FALLA"]])

    total = {}
    por_suite = {}
    for r in resultados:
        total[r["estado"]] = total.get(r["estado"], 0) + 1
        por_suite.setdefault(r["suite"], {}).setdefault(r["estado"], 0)
        por_suite[r["suite"]][r["estado"]] += 1
    estados = ["OK", "CORREGIDO", "DETECTADO", "HALLAZGO CONFIRMADO", "OBSERVADO", "FALLA"]
    L = ["# Resultados de la corrida de pruebas de calidad de datos", "",
         f"Generado por `ejecutar_pruebas_calidad.py` el {datetime.date.today().isoformat()}. "
         f"Pruebas ejecutadas: **{len(resultados)}** | Fallas: **{total.get('FALLA', 0)}**.", "",
         "## Resumen por suite", "",
         "| Suite | Pruebas | " + " | ".join(estados) + " |", "|---|---:|" + "---:|" * len(estados)]
    for s in sorted(por_suite):
        n = sum(por_suite[s].values())
        L.append(f"| {s} | {n} | " + " | ".join(str(por_suite[s].get(e, 0)) for e in estados) + " |")
    L.append(f"| **Total** | **{len(resultados)}** | " + " | ".join(f"**{total.get(e, 0)}**" for e in estados) + " |")
    L += ["", "## Pruebas que cambiaron de estado tras aplicar las correcciones", "",
          "| Prueba | Descripcion | Antes | Despues | Esperado |", "|---|---|---:|---:|---:|"]
    for r in resultados:
        if r["estado"] == "CORREGIDO":
            L.append(f"| {r['id']} | {r['descripcion']} | {fmt(r['antes'])} | {fmt(r['despues'])} | {fmt(r['esperado'])} |")
    L += ["", "## Hallazgos nuevos (no registrados en EA1-EA3)", "",
          "| Prueba | Descripcion | Casos |", "|---|---|---:|"]
    for r in resultados:
        if r["tipo"] == "HALLAZGO":
            L.append(f"| {r['id']} | {r['descripcion']} | {fmt(r['antes'])} |")
    L += ["", "## Observaciones (caracteristicas del dato que no se corrigen)", "",
          "| Prueba | Descripcion | Casos |", "|---|---|---:|"]
    for r in resultados:
        if r["tipo"] == "OBSERVACION":
            L.append(f"| {r['id']} | {r['descripcion']} | {fmt(r['antes'])} |")
    L += ["", "El detalle de cada prueba esta en `resultados_pruebas.csv` y los registros afectados en `detalle_anomalias.csv`.", ""]
    with open(os.path.join(OUT_DIR, "INFORME_resultados.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(L))


if __name__ == "__main__":
    sys.exit(main())
