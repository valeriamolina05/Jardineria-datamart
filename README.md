# Jardinería: modelo estrella, staging, ETL y calidad de datos

Valeria Molina Caro · Bases de Datos II · Docente: Carolina Marquez Narvaez · Universidad Digital de Antioquia

Este repositorio reúne todo el trabajo hecho sobre la base de datos Jardinería, que guarda las oficinas, empleados, clientes, productos, pedidos y pagos de una empresa de venta de plantas y herramientas de jardinería.

El trabajo avanza por etapas, y cada una tiene su carpeta:

1. **Modelo estrella (EA1):** diseño de un data mart de ventas.
2. **Staging (EA2):** base intermedia con los datos depurados y sus respaldos.
3. **ETL y data mart (EA3):** proceso que lleva los datos del origen al data mart, con consultas de análisis.
4. **Pruebas de calidad de datos:** revisan que los datos de las tres etapas sean correctos.

## Carpetas

```
01_EA1_Modelo_Estrella/     informe, script SQL y diagrama del modelo
02_EA2_Staging/             informe, scripts y respaldos de staging
03_EA3_ETL_DataMart/        informe, scripts del ETL, resultados y respaldos
04_Pruebas_Calidad_Datos/   pruebas, correcciones, resultados e informe de calidad
```

## Pruebas de calidad de datos

Son 237 pruebas. Revisan que no falten datos, que no haya duplicados, que las relaciones entre tablas estén completas, que los valores sean válidos y que los totales cuadren entre una etapa y la siguiente. Todas pasan.

Para ejecutarlas, hace falta Python 3:

```bash
cd 04_Pruebas_Calidad_Datos
python3 ejecutar_pruebas_calidad.py
```

El informe completo, con los hallazgos y las correcciones, está en `04_Pruebas_Calidad_Datos/INFORME_CALIDAD_DATOS.md`.
