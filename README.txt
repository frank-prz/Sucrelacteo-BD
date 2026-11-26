# Sucrelácteo – Base de Datos del Sistema de Gestión del Sector Lácteo

## Descripción del proyecto

Sucrelácteo es un proyecto académico orientado al diseño e implementación de una base de datos para la gestión integral del sector lácteo. El sistema modela los procesos involucrados en la producción, recolección, control de calidad, almacenamiento, transformación y distribución de productos derivados de la leche.

La solución permite administrar de forma estructurada la información relacionada con productores, fincas, centros de acopio, rutas de recolección, recepciones de leche, controles sanitarios, procesos de producción, inventarios, pedidos, facturación, distribución y usuarios del sistema.

Este repositorio contiene todos los entregables correspondientes a la base de datos del proyecto, incluyendo scripts SQL, estructuras avanzadas de base de datos y documentación técnica.

---

# Tecnologías utilizadas

Las tecnologías y herramientas utilizadas durante el desarrollo del proyecto son:

- MySQL
- MySQL Workbench
- SQL
- Git
- GitHub

---

# Requisitos previos

Antes de ejecutar los scripts del proyecto es necesario contar con:

- MySQL Server instalado y funcionando.
- Una instancia activa de MySQL.
- MySQL Workbench (opcional, utilizado como entorno de desarrollo y ejecución).
- Permisos suficientes para crear:
  - Bases de datos.
  - Tablas.
  - Vistas.
  - Funciones almacenadas.
  - Procedimientos almacenados.
  - Triggers.
  - Roles y usuarios.

> Importante: Utilizar una versión compatible de MySQL con soporte para vistas, funciones, procedimientos, triggers y control transaccional.

---

# Estructura del repositorio

```text
Sucrelacteo-BD/
│
├── README.md
│
├── scripts/
│   ├── 01_SUCRELACTEO_EN.sql
│   ├── 02_DDL_RETOS.sql
│   ├── 03_DML.sql
│   ├── 04_views.sql
│   ├── 05_functions.sql
│   ├── 06_procedures.sql
│   ├── 07_triggers.sql
│   ├── 08_DCL.sql
│   ├── 09_TCL.sql
│   └── 10_PRUEBAS.sql
│
├── docs/
│   └── Documentacion_Tecnica.pdf
│
└── migrations/
    └── .gitkeep
```

## Contenido de las carpetas

### scripts/

Contiene todos los scripts SQL necesarios para construir, poblar, administrar y probar la base de datos.

### docs/

Contiene la documentación técnica del proyecto, incluyendo el diseño, las decisiones de modelado y las reglas de negocio implementadas.

### migrations/

Carpeta reservada para futuras modificaciones, actualizaciones o migraciones de la base de datos.

---

# Orden de ejecución de los scripts

Los scripts deben ejecutarse respetando estrictamente el siguiente orden para evitar errores de dependencias entre objetos.

## 1. 01_SUCRELACTEO_EN.sql

Función:

- Crea los esquemas de la base de datos.
- Define las tablas principales del sistema.
- Establece claves primarias y foráneas.
- Implementa las relaciones del modelo de datos.
- Construye la estructura base del proyecto.

Dependencias:

- Ninguna.

---

## 2. 02_DDL_RETOS.sql

Función:

- Realiza ajustes estructurales al modelo.
- Crea la tabla de controles de calidad.
- Agrega restricciones CHECK.
- Agrega índices de optimización.
- Implementa clasificación de leche.
- Implementa mecanismos de trazabilidad.

Dependencias:

- 01_SUCRELACTEO_EN.sql

---

## 3. 03_DML.sql

Función:

- Inserta los datos de prueba.
- Registra productores, fincas y clientes.
- Carga rutas, vehículos y centros de acopio.
- Registra recepciones de leche.
- Registra controles de calidad.
- Inserta lotes de producción.
- Registra productos procesados.
- Inserta pedidos, facturas y pagos.
- Inserta usuarios y roles.
- Incluye consultas y validaciones del modelo.

Dependencias:

- 01_SUCRELACTEO_EN.sql
- 02_DDL_RETOS.sql

---

## 4. 04_views.sql

Función:

Crea vistas para:

- Monitoreo de entregas pendientes.
- Consolidación de calidad de leche.
- Indicadores de rendimiento.
- Inventario de productos.
- Resumen de pedidos.
- Resumen de recepciones.

Dependencias:

- 01_SUCRELACTEO_EN.sql
- 02_DDL_RETOS.sql
- 03_DML.sql

---

## 5. 05_functions.sql

Función:

Implementa funciones almacenadas para:

- Calcular capacidad disponible de tanques.
- Calcular tasa de aceptación por productor.
- Validar aptitud sanitaria de la leche.
- Calcular subtotales.
- Calcular valores con impuestos.

Dependencias:

- 01_SUCRELACTEO_EN.sql
- 02_DDL_RETOS.sql
- 03_DML.sql

---

## 6. 06_procedures.sql

Función:

Implementa procedimientos almacenados para:

- Registrar recepciones de leche.
- Registrar controles de calidad.
- Procesamiento integral de acopio.
- Creación de pedidos.
- Registro de productos procesados.

Dependencias:

- 01_SUCRELACTEO_EN.sql
- 02_DDL_RETOS.sql
- 03_DML.sql
- 05_functions.sql

---

## 7. 07_triggers.sql

Función:

Implementa triggers para:

- Actualización automática de tanques.
- Control de capacidad máxima.
- Auditoría de modificaciones.
- Validación de trazabilidad.
- Control de inventarios y distribución.

Dependencias:

- 01_SUCRELACTEO_EN.sql
- 02_DDL_RETOS.sql
- 03_DML.sql

---

## 8. 08_DCL.sql

Función:

Implementa mecanismos de seguridad mediante:

- Creación de usuarios.
- Creación de roles.
- Asignación de permisos.
- Revocación de privilegios.
- Control de acceso a módulos específicos.

Dependencias:

- Scripts 01 al 07.

---

## 9. 09_TCL.sql

Función:

Implementa escenarios de control transaccional utilizando:

- START TRANSACTION
- COMMIT
- ROLLBACK
- SAVEPOINT

Permite demostrar el manejo seguro de operaciones críticas del sistema.

Dependencias:

- 01_SUCRELACTEO_EN.sql
- 02_DDL_RETOS.sql
- 03_DML.sql
- 07_triggers.sql

---

## 10. 10_PRUEBAS.sql

Función:

Contiene pruebas de validación para:

- Vistas.
- Funciones.
- Procedimientos.
- Triggers.
- Restricciones.
- Integridad referencial.
- Reglas de negocio.

Dependencias:

- Todos los scripts anteriores.

---

# Dependencias generales

La correcta ejecución del proyecto requiere respetar el orden numérico de los scripts.

Las dependencias principales son:

- La estructura base es creada en el Script 01.
- El Script 02 amplía dicha estructura.
- El Script 03 carga los datos necesarios para las pruebas.
- Las vistas dependen de las tablas y datos existentes.
- Los procedimientos utilizan funciones creadas previamente.
- Los roles y permisos requieren que todos los objetos de base de datos ya existan.
- El Script 10 valida el funcionamiento completo del sistema.

---

# Documentación técnica

La documentación técnica del proyecto se encuentra disponible en:

```text
docs/Documentacion_Tecnica.pdf
```

En ella se describen:

- Diseño del modelo de datos.
- Reglas de negocio implementadas.
- Arquitectura general.
- Justificación de decisiones técnicas.
- Estructura de los entregables.

---

# Consideraciones importantes

- No modificar la lógica de los scripts sin previa validación del equipo.
- Ejecutar siempre los archivos en el orden establecido.
- Los scripts fueron diseñados para funcionar de forma secuencial y presentan dependencias entre sí.
- El Script 10 es exclusivamente para pruebas y validación final del sistema.

---

# Autores

Proyecto académico desarrollado por el equipo Sucrelácteo para la implementación de una base de datos orientada a la gestión integral del sector lácteo.
