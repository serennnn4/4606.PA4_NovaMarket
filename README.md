# 📊 PA4 | NovaMarket - Automatización y Seguridad

> **Programación Avanzada de Base de Datos (30627) · ISIL**  
> **Motor:** Microsoft SQL Server | Autenticación de Windows | Instancia local


## 👥 Integrantes:

| N° | Integrantes | Usuario GitHub | Actividad | Archivos |
| :--- | :--- | :--- | :--- | :--- |
| 1 | **Rodrigo Gómez Carrasco · 72207949@mail.isil.pe** | `@rdkhub` | **Base de Datos:** Esquema `PA4_NovaMarket` y carga inicial | `00_base_de_datos.sql` |
| 2 | **Nadia Mabel Vinces Asca · 70474181@mail.isil.pe** | `@whitecatador` | **Actividad 1:** Triggers | `01_Actividad_Triggers.sql` |
| 3 | **Jean Luc Mellet del Castillo · 73994056@mail.isil.pe** | `@usuario3` | **Actividad 2:** Funciones Escalares y de Tabla | `02_Actividad_Funciones.sql` |
| 4 | **Pendiente** | `@usuario4` | **Actividad 3:** Cursores y Evaluación Crítica | `03_cursores.sql` |
| 5 | **Luigui Alva Sánchez · 48584750@mail.isil.pe y María Fernanda León Catalán · 75443768@mail.isil.pe** |`@onzo95` y `@serennnn4` | **Actividad 4:** Seguridad, Usuarios y Roles | `04_Actividad_SeguridadAutenticacion.sql` |


## Descripción:
Se diseñó el siguiente proyecto para la organización **NovaMarket**, empresa comercializadora de equipamiento tecnológico que requiere administrar sus clientes, catálogo de productos y operaciones comerciales mediante SQL Server. En la base de datos PA4_NovaMarket hemos resuelto la necesidad de automatizar respuestas ante cambios críticos en los datos, encapsular cálculos repetitivos en el servidor, evaluar el impacto de recorrer registros fila por fila y restringir el acceso según el perfil operativo de cada trabajador, evitando modificaciones no autorizadas o exposición de información sensible.

## Objetivo:
Aplicar triggers, funciones, cursores y perfiles de acceso en SQL Server para automatizar tareas diarias y proteger la información de la empresa según el rol de cada usuario.

---

## 🛠️ Desarrollo por Actividades
Dividimos el desarrollo en los siguientes puntos:  

* **Base de Datos (`00_base_de_datos.sql`):**
Se realizó el esquema PA4_NovaMarket con 8 tablas (Categoria, Proveedor, Producto, Cliente, Empleado, Pedido, DetallePedido y Pago), aplicando restricciones PRIMARY KEY, FOREIGN KEY, UNIQUE y CHECK, además de cargar los datos de prueba iniciales que sirven de base común para todo el equipo.

* **Actividad 1 – Desencadenantes (`01_Actividad_Triggers.sql`):**
Se implementaron dos triggers DML utilizando las tablas virtuales inserted y deleted: trg_Cliente_CambioCiudad (AFTER UPDATE sobre Cliente), que registra automáticamente en AuditoriaCliente la ciudad anterior y la nueva junto al usuario y fecha; y trg_Detalle_DescuentaStock (AFTER INSERT sobre DetallePedido), que valida si hay inventario disponible antes de descontar el stock en Producto, cancelando la operación con ROLLBACK y THROW si el stock es insuficiente.

* **Actividad 2 – Funciones Escalares y de Tabla (`02_Actividad_Funciones.sql`):**
Se encapsularon cálculos y consultas frecuentes del negocio creando dos funciones definidas por el usuario: la función escalar dbo.fn_TotalPedido, que recibe un @PedidoID y devuelve el monto total aplicando descuentos; y la función de tabla en línea dbo.fn_ProductosBajoStock, que retorna los productos activos cuyo stock es menor o igual al mínimo requerido junto con su proveedor para gestionar reposiciones.

* **Actividad 3 – Cursores y Evaluación Crítica (`03_Actividad_Cursores.sql`):**

* **Actividad 4 – Autenticación, Usuarios, Roles y Seguridad (`04_Actividad_SeguridadAutenticacion.sql`):**
Implementamos el modelo de seguridad bajo **Autenticación Mixta** (Windows + SQL Server), creando 4 inicios de sesión (login_admin_rosa, login_vendedor_martin, login_almacen_sofia, login_analista_andres) vinculados a 4 roles alineados con los cargos de dbo.Empleado (rol_admin, rol_vendedor, rol_almacenero y rol_analista). Se aplicaron permisos granulares DCL (GRANT y DENY a nivel de tabla y columna), se configuró la cadena criptográfica (MASTER KEY, cert_NovaMarket y sk_NovaMarket) y se validaron accesos y bloqueos mediante EXECUTE AS USER, TRY/CATCH y transacciones reversibles



## 💡Solución propuesta:
* Entregamos scripts SQL modulares e idempotentes que se ejecutan secuencialmente sobre PA4_NovaMarket sin errores de duplicidad al re-ejecutarse
* Automatizamos auditorías y control de inventario en tiempo real directamente desde el motor mediante trg_Cliente_CambioCiudad y trg_Detalle_DescuentaStock, asegurando que ninguna inserción o actualización omita las reglas del negocio.
* Estandarizamos el cálculo de totales y alertas de reposición con fn_TotalPedido y fn_ProductosBajoStock, contrastando cuándo conviene devolver un valor escalar frente a un conjunto tabular combinable con JOIN.
* Evaluamos críticamente el recorrido secuencial fila por fila mediante cursores frente a operaciones basadas en conjuntos, sustentando su impacto en memoria, bloqueos y escalabilidad.
* Implementamos un control de acceso basado en roles bajo el **principio de mínimo privilegio**, complementado con claves maestras, claves simétricas y certificados digitales para proteger los datos en reposo y en tránsitO

## 👇Indicaciones:

PRIMERO, SQL Server Management Studio (SSMS) y conectarse a la instancia local con Autenticación de Windows (asegurándose de tener habilitado el *Modo Mixto* si se desea probar conexión directa con los logins SQL) DESPUÉS, ejecutar los scripts completos (F5) en el siguiente orden:

1. Ejecutar el script base del proyecto (`00_base_de_datos.sql`) para crear la base de datos PA4_NovaMarket, sus 8 tablas y cargar los datos iniciales
2. Abrir y ejecutar el script de la **Actividad 1** (`01_Actividad_Triggers.sql`) para crear AuditoriaCliente, compilar los triggers y correr las pruebas de cambio de ciudad y descuento de stock
3. Abrir y ejecutar el script de la **Actividad 2** (`02_Actividad_Funciones.sql`) para crear fn_TotalPedido y fn_ProductosBajoStock y visualizar sus consultas de consumo
4. Abrir y ejecutar el script de la **Actividad 3** (`03_Actividad_Cursores.sql`)
5. Abrir y ejecutar el script de la **Actividad 4** (`04_Actividad_SeguridadAutenticacion.sql`) para verificar el modo de autenticación, crear logins, roles, usuarios y objetos criptográficos, auditar metadatos y correr la batería de pruebas de permisos (EXECUTE AS USER).

## 📸Evidencias:

### Actividad 4 
* Se verificó que la instancia trabaje en Modo Mixto y se auditó mediante vistas del sistema que los 4 logins quedaron enlazados a sus respectivos usuarios, roles y objetos criptográficos (cert_NovaMarket y sk_NovaMarket.

<img width="503" height="582" alt="image" src="https://github.com/user-attachments/assets/a0202d67-9a8d-46b9-a190-3d2f4aa1054f" />

* Se ejecutaron las pruebas simulando cada perfil con EXECUTE AS USER dentro de transacciones con ROLLBACK para no alterar los datos reales:
  * El vendedor (usr_vendedor_martin) registra pagos con éxito, pero el motor le bloquea leer Empleado y eliminar registros en Pedido.
  * El almacenero (usr_almacen_sofia) actualiza el stock en Producto, pero tiene denegado modificar PrecioLista y consultar Pago.
  * El analista (usr_analista_andres) consulta reportes y totales de ventas, pero no puede modificar ningún pedido.
  * El administrador (usr_admin_rosa) accede sin restricciones a todas las tablas y operaciones.

<img width="996" height="739" alt="image" src="https://github.com/user-attachments/assets/e6c085d8-1454-46d0-bc3c-43d09adbfdd6" />

* Se eligió la Autenticación Mixta para separar la administración local del servidor (Windows) de los accesos operativos de la tienda (logins SQL), permitiendo gestionar cuentas independientes del sistema operativo.
* En lugar de asignar permisos usuario por usuario, se crearon 4 roles alineados a los cargos de dbo.Empleado (rol_admin, rol_vendedor, rol_almacenero y rol_analista) aplicando GRANT y DENY por tabla y columna para evitar borrados accidentales, cambios de precio no autorizados o fuga de datos.

<img width="350" height="669" alt="image" src="https://github.com/user-attachments/assets/7404b066-75ee-4e55-b289-2cb8795d12c6" />

* Mientras los roles controlan quién ingresa y qué puede hacer, la Clave Maestra, el certificado (cert_NovaMarket) y la clave simétrica (sk_NovaMarket) protegen los datos almacenados en disco, las copias de seguridad y la conexión, además de servir para firmar módulos T-SQL.

<img width="341" height="355" alt="image" src="https://github.com/user-attachments/assets/2b4034b3-f5bb-4ed4-aa5f-1ed80806173f" />
















## 🎯Conclusiones:
* El uso de **desencadenantes (Triggers)** con las tablas virtuales inserted y deleted permite auditar cambios sensibles (trg_Cliente_CambioCiudad) y validar reglas que cruzan múltiples tablas (trg_Detalle_DescuentaStock) de forma automática desde el servidor, sin depender de validaciones externas.

* Las **funciones escalares y de tipo tabla** (fn_TotalPedido y fn_ProductosBajoStock) modularizan la lógica de negocio de NovaMarket; mientras las escalares resuelven cálculos puntuales dentro de SELECT o WHERE, las funciones de tabla en línea se integran al plan de ejecución como vistas parametrizables, evitando el costo de ejecución fila por fila.

* El análisis de **cursores** confirma que, aunque permiten procesar registros de manera secuencial cuando se requiere lógica fila por fila, generan mayor consumo de memoria, bloqueos y menor escalabilidad frente a las **consultas basadas en conjuntos**.

* La implementación de **roles personalizados bajo Autenticación Mixta** garantiza el principio de mínimo privilegio en NovaMarket mediante restricciones granulares (GRANT y DENY por tabla y columna), mientras que la **Clave Maestra, certificado y clave simétrica** resguardan la confidencialidad de los datos en reposo y en tránsito.
