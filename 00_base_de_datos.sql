/* ============================================================
   PA4 - Base de datos del caso: NovaMarket
   Curso: Programación Avanzada de Base de Datos (30627)
   Cobertura: sesiones 11 a 13 (triggers, funciones, cursores y seguridad)
   Motor: SQL Server | Autenticación de Windows | instancia local

   Crea la base PA4_NovaMarket con las tablas del caso (clientes,
   productos y operaciones) y sus datos de prueba.

   Se puede ejecutar completo (F5) las veces que haga falta: si la base
   ya existe, la borra y la vuelve a crear desde cero.
   ============================================================ */

USE master;
GO

-- 1. Crear la base de datos (si existe, se elimina primero)
IF DB_ID('PA4_NovaMarket') IS NOT NULL
BEGIN
    ALTER DATABASE PA4_NovaMarket SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE PA4_NovaMarket;
END;
GO

CREATE DATABASE PA4_NovaMarket;
GO

USE PA4_NovaMarket;
GO

/* ============================================================
   TABLAS MAESTRAS
   ============================================================ */

-- 2. Categoria
CREATE TABLE dbo.Categoria (
    CategoriaID  INT IDENTITY(1,1) NOT NULL,
    Nombre       VARCHAR(50) NOT NULL,
    CONSTRAINT PK_Categoria PRIMARY KEY (CategoriaID),
    CONSTRAINT UQ_Categoria_Nombre UNIQUE (Nombre)
);
GO

-- 3. Proveedor
CREATE TABLE dbo.Proveedor (
    ProveedorID  INT IDENTITY(1,1) NOT NULL,
    RUC          CHAR(11)     NOT NULL,
    RazonSocial  VARCHAR(100) NOT NULL,
    Ciudad       VARCHAR(50)  NOT NULL,
    Telefono     VARCHAR(20)  NULL,
    Activo       BIT          NOT NULL CONSTRAINT DF_Proveedor_Activo DEFAULT 1,
    CONSTRAINT PK_Proveedor PRIMARY KEY (ProveedorID),
    CONSTRAINT UQ_Proveedor_RUC UNIQUE (RUC)
);
GO

-- 4. Producto
--    PrecioCosto sirve para calcular margen y ganancia.
--    StockMinimo marca cuándo un producto necesita reposición.
CREATE TABLE dbo.Producto (
    ProductoID   INT IDENTITY(1,1) NOT NULL,
    CategoriaID  INT           NOT NULL,
    ProveedorID  INT           NOT NULL,
    Nombre       VARCHAR(100)  NOT NULL,
    PrecioCosto  DECIMAL(10,2) NOT NULL,
    PrecioLista  DECIMAL(10,2) NOT NULL,
    Stock        INT           NOT NULL CONSTRAINT DF_Producto_Stock DEFAULT 0,
    StockMinimo  INT           NOT NULL CONSTRAINT DF_Producto_StockMin DEFAULT 5,
    Activo       BIT           NOT NULL CONSTRAINT DF_Producto_Activo DEFAULT 1,
    CONSTRAINT PK_Producto PRIMARY KEY (ProductoID),
    CONSTRAINT FK_Producto_Categoria FOREIGN KEY (CategoriaID) REFERENCES dbo.Categoria(CategoriaID),
    CONSTRAINT FK_Producto_Proveedor FOREIGN KEY (ProveedorID) REFERENCES dbo.Proveedor(ProveedorID),
    CONSTRAINT UQ_Producto_Nombre UNIQUE (Nombre),
    CONSTRAINT CK_Producto_PrecioCosto CHECK (PrecioCosto > 0),
    CONSTRAINT CK_Producto_PrecioLista CHECK (PrecioLista > 0),
    CONSTRAINT CK_Producto_Stock CHECK (Stock >= 0),
    CONSTRAINT CK_Producto_StockMinimo CHECK (StockMinimo >= 0)
);
GO

-- 5. Cliente
--    Documento: DNI (8 dígitos) para personas o RUC (11) para empresas.
CREATE TABLE dbo.Cliente (
    ClienteID      INT IDENTITY(1,1) NOT NULL,
    Documento      VARCHAR(11)  NOT NULL,
    Nombre         VARCHAR(100) NOT NULL,
    TipoCliente    VARCHAR(10)  NOT NULL,
    Ciudad         VARCHAR(50)  NOT NULL,
    Correo         VARCHAR(100) NULL,
    Telefono       VARCHAR(20)  NULL,
    Activo         BIT          NOT NULL CONSTRAINT DF_Cliente_Activo DEFAULT 1,
    FechaRegistro  DATE         NOT NULL CONSTRAINT DF_Cliente_Fecha DEFAULT (CAST(GETDATE() AS DATE)),
    CONSTRAINT PK_Cliente PRIMARY KEY (ClienteID),
    CONSTRAINT UQ_Cliente_Documento UNIQUE (Documento),
    CONSTRAINT CK_Cliente_Tipo CHECK (TipoCliente IN ('Persona','Empresa'))
);
GO

-- 6. Empleado
CREATE TABLE dbo.Empleado (
    EmpleadoID    INT IDENTITY(1,1) NOT NULL,
    Documento     CHAR(8)      NOT NULL,
    Nombre        VARCHAR(100) NOT NULL,
    Cargo         VARCHAR(20)  NOT NULL,
    Correo        VARCHAR(100) NOT NULL,
    FechaIngreso  DATE         NOT NULL,
    Activo        BIT          NOT NULL CONSTRAINT DF_Empleado_Activo DEFAULT 1,
    CONSTRAINT PK_Empleado PRIMARY KEY (EmpleadoID),
    CONSTRAINT UQ_Empleado_Documento UNIQUE (Documento),
    CONSTRAINT UQ_Empleado_Correo UNIQUE (Correo),
    CONSTRAINT CK_Empleado_Cargo CHECK (Cargo IN ('Administrador','Vendedor','Almacenero','Analista'))
);
GO

/* ============================================================
   TABLAS DE OPERACIONES
   ============================================================ */

-- 7. Pedido (cabecera)
--    EmpleadoID va en NULL cuando el pedido entra por la Web (no lo atiende
--    ningún vendedor).
CREATE TABLE dbo.Pedido (
    PedidoID     INT IDENTITY(1,1) NOT NULL,
    ClienteID    INT         NOT NULL,
    EmpleadoID   INT         NULL,
    FechaPedido  DATE        NOT NULL CONSTRAINT DF_Pedido_Fecha DEFAULT (CAST(GETDATE() AS DATE)),
    Estado       VARCHAR(15) NOT NULL CONSTRAINT DF_Pedido_Estado DEFAULT 'PENDIENTE',
    Canal        VARCHAR(30) NOT NULL,
    CONSTRAINT PK_Pedido PRIMARY KEY (PedidoID),
    CONSTRAINT FK_Pedido_Cliente  FOREIGN KEY (ClienteID)  REFERENCES dbo.Cliente(ClienteID),
    CONSTRAINT FK_Pedido_Empleado FOREIGN KEY (EmpleadoID) REFERENCES dbo.Empleado(EmpleadoID),
    CONSTRAINT CK_Pedido_Estado CHECK (Estado IN ('CONFIRMADO','PENDIENTE','ANULADO')),
    CONSTRAINT CK_Pedido_Canal  CHECK (Canal IN ('Web','Tienda','WhatsApp','Teléfono'))
);
GO

-- 8. DetallePedido
--    PrecioUnitario guarda el precio al momento de la venta.
--    Descuento es un porcentaje (0 a 30).
--    Subtotal de una línea = Cantidad * PrecioUnitario * (1 - Descuento / 100)
CREATE TABLE dbo.DetallePedido (
    DetalleID       INT IDENTITY(1,1) NOT NULL,
    PedidoID        INT           NOT NULL,
    ProductoID      INT           NOT NULL,
    Cantidad        INT           NOT NULL,
    PrecioUnitario  DECIMAL(10,2) NOT NULL,
    Descuento       DECIMAL(5,2)  NOT NULL CONSTRAINT DF_Detalle_Descuento DEFAULT 0,
    CONSTRAINT PK_DetallePedido PRIMARY KEY (DetalleID),
    CONSTRAINT FK_Detalle_Pedido   FOREIGN KEY (PedidoID)   REFERENCES dbo.Pedido(PedidoID),
    CONSTRAINT FK_Detalle_Producto FOREIGN KEY (ProductoID) REFERENCES dbo.Producto(ProductoID),
    CONSTRAINT UQ_Detalle_PedidoProducto UNIQUE (PedidoID, ProductoID),
    CONSTRAINT CK_Detalle_Cantidad  CHECK (Cantidad > 0),
    CONSTRAINT CK_Detalle_Precio    CHECK (PrecioUnitario > 0),
    CONSTRAINT CK_Detalle_Descuento CHECK (Descuento BETWEEN 0 AND 30)
);
GO

-- 9. Pago
--    Un pedido puede pagarse en una o varias partes.
CREATE TABLE dbo.Pago (
    PagoID     INT IDENTITY(1,1) NOT NULL,
    PedidoID   INT           NOT NULL,
    FechaPago  DATE          NOT NULL,
    Monto      DECIMAL(10,2) NOT NULL,
    Metodo     VARCHAR(15)   NOT NULL,
    CONSTRAINT PK_Pago PRIMARY KEY (PagoID),
    CONSTRAINT FK_Pago_Pedido FOREIGN KEY (PedidoID) REFERENCES dbo.Pedido(PedidoID),
    CONSTRAINT CK_Pago_Monto  CHECK (Monto > 0),
    CONSTRAINT CK_Pago_Metodo CHECK (Metodo IN ('Efectivo','Tarjeta','Transferencia','Yape'))
);
GO

/* ============================================================
   DATOS DE PRUEBA
   Los IDENTITY salen en el orden de cada lista (1, 2, 3...).
   ============================================================ */

-- 10. Categorías (6)
INSERT INTO dbo.Categoria (Nombre) VALUES
('Redes'),
('Seguridad'),
('Accesorios'),
('Cómputo'),
('Almacenamiento'),
('Energía');
GO

-- 11. Proveedores (5)
INSERT INTO dbo.Proveedor (RUC, RazonSocial, Ciudad, Telefono) VALUES
('20512345671', 'TecnoRed Distribuciones S.A.C.', 'Lima', '014561230'),
('20498765432', 'Seguridad Andina E.I.R.L.', 'Arequipa', '054223344'),
('20601122334', 'Importaciones Delta S.A.', 'Lima', '017778899'),
('20555566778', 'CompuMayor Perú S.A.C.', 'Lima', '013334455'),
('20477788990', 'Energía Total del Norte S.A.C.', 'Trujillo', '044556677');
GO

-- 12. Productos (25)
--     (CategoriaID, ProveedorID, Nombre, PrecioCosto, PrecioLista, Stock, StockMinimo, Activo)
INSERT INTO dbo.Producto (CategoriaID, ProveedorID, Nombre, PrecioCosto, PrecioLista, Stock, StockMinimo, Activo) VALUES
(1, 1, 'Router WiFi 6 AX1800'              ,   190.00,   289.90,   40,  10, 1),
(1, 1, 'Switch Gigabit 8 puertos'          ,    75.00,   119.90,    3,   5, 1),
(1, 1, 'Access Point empresarial'          ,   310.00,   459.00,   15,   5, 1),
(1, 3, 'Cable UTP Cat6 caja 305 m'         ,   260.00,   389.00,   12,   4, 1),
(1, 1, 'Repetidor WiFi doble banda'        ,    55.00,    99.90,   30,   5, 0),
(2, 2, 'Firewall UTM'                      ,  1350.00,  1890.00,    1,   2, 1),
(2, 2, 'Cámara IP 2MP'                     ,   120.00,   189.00,   35,  10, 1),
(3, 3, 'Patch cord Cat6 2 m'               ,     6.50,    12.90,  300,  50, 1),
(3, 3, 'Tester de red RJ45'                ,    45.00,    79.90,    0,   5, 1),
(3, 3, 'Organizador de cables'             ,    12.00,    24.90,  150,  30, 1),
(4, 4, 'Laptop Core i5 16GB'               ,  2450.00,  3199.00,    8,   3, 1),
(4, 4, 'Monitor 24 pulgadas IPS'           ,   420.00,   599.00,   20,   5, 1),
(4, 4, 'Teclado y mouse inalámbrico'       ,    55.00,    89.90,   60,  15, 1),
(4, 4, 'Mini PC Ryzen 5'                   ,  1650.00,  2190.00,    4,   3, 1),
(5, 4, 'Disco SSD 1TB NVMe'                ,   220.00,   329.00,   25,   8, 1),
(5, 4, 'Disco duro externo 2TB'            ,   230.00,   349.00,   18,   5, 1),
(5, 3, 'Memoria USB 64GB'                  ,    14.00,    29.90,  120,  30, 1),
(5, 1, 'NAS 2 bahías'                      ,  1100.00,  1499.00,    2,   2, 1),
(6, 5, 'UPS 1200VA'                        ,   380.00,   549.00,   10,   4, 1),
(6, 5, 'Estabilizador 1000VA'              ,    95.00,   149.90,   22,   6, 1),
(6, 5, 'Regleta 8 tomas con protección'    ,    28.00,    49.90,   80,  20, 1),
(2, 2, 'Grabador NVR 8 canales'            ,   520.00,   749.00,    6,   3, 1),
(2, 2, 'Cerradura biométrica'              ,   360.00,   529.00,    0,   2, 1),
(4, 4, 'Impresora multifuncional'          ,   640.00,   899.00,    7,   3, 0),
(3, 3, 'Soporte de monitor doble'          ,    85.00,   139.90,   14,   5, 1);
GO

-- 13. Clientes (20: 14 personas y 6 empresas; 2 inactivos, el 10 y el 19)
INSERT INTO dbo.Cliente (Documento, Nombre, TipoCliente, Ciudad, Correo, Telefono, Activo, FechaRegistro) VALUES
('70100001', 'Ana Ramírez Torres', 'Persona', 'Lima', 'ana.ramirez@correo.pe', '987100001', 1, '2025-02-10'),
('70100002', 'Carlos Flores Medina', 'Persona', 'Arequipa', 'carlos.flores@correo.pe', '987100002', 1, '2025-03-05'),
('70100003', 'Bertha Quispe Huamán', 'Persona', 'Cusco', NULL, '987100003', 1, '2025-04-18'),
('70100004', 'Diego Salazar Vega', 'Persona', 'Lima', 'diego.salazar@correo.pe', NULL, 1, '2025-06-22'),
('70100005', 'Elena Torres Paredes', 'Persona', 'Trujillo', 'elena.torres@correo.pe', '987100005', 1, '2025-08-01'),
('70100006', 'Fabricio Mendoza Rojas', 'Persona', 'Piura', 'fabricio.mendoza@correo.pe', '987100006', 1, '2025-09-14'),
('70100007', 'Gabriela Ríos Campos', 'Persona', 'Lima', 'gabriela.rios@correo.pe', '987100007', 1, '2026-01-09'),
('70100008', 'Hugo Castillo Salas', 'Persona', 'Arequipa', NULL, NULL, 1, '2026-03-27'),
('70100009', 'Isabel Vargas León', 'Persona', 'Chiclayo', 'isabel.vargas@correo.pe', '987100009', 1, '2026-06-30'),
('70100010', 'Jorge Palomino Cruz', 'Persona', 'Lima', 'jorge.palomino@correo.pe', '987100010', 0, '2025-01-15'),
('20600011112', 'Inversiones Kallpa S.A.C.', 'Empresa', 'Lima', 'compras@kallpa.pe', '014440011', 1, '2025-02-20'),
('20600022223', 'Colegio San Marcos del Sur', 'Empresa', 'Arequipa', 'logistica@sanmarcos.edu.pe', '054330022', 1, '2025-05-11'),
('20600033334', 'Clínica Santa Lucía S.A.', 'Empresa', 'Lima', 'ti@santalucia.pe', '017220033', 1, '2025-07-03'),
('20600044445', 'Transportes Rápido Norte E.I.R.L.', 'Empresa', 'Trujillo', 'admin@rapidonorte.pe', '044110044', 1, '2025-10-28'),
('20600055556', 'Hotel Mirador Andino S.A.C.', 'Empresa', 'Cusco', 'sistemas@miradorandino.pe', '084220055', 1, '2026-02-14'),
('70100016', 'Karen Huertas Díaz', 'Persona', 'Lima', 'karen.huertas@correo.pe', '987100016', 1, '2026-04-05'),
('70100017', 'Luis Ccama Mamani', 'Persona', 'Puno', NULL, '987100017', 1, '2026-05-19'),
('70100018', 'Mónica Alarcón Ruiz', 'Persona', 'Lima', 'monica.alarcon@correo.pe', '987100018', 1, '2026-07-22'),
('20600066667', 'Constructora Pilares S.A.C.', 'Empresa', 'Piura', 'compras@pilares.pe', '073330066', 0, '2025-03-30'),
('70100020', 'Néstor Villanueva Ortiz', 'Persona', 'Huancayo', 'nestor.villanueva@correo.pe', '987100020', 1, '2026-10-02');
GO

-- 14. Empleados (7: 1 administrador, 4 vendedores, 1 almacenero, 1 analista)
INSERT INTO dbo.Empleado (Documento, Nombre, Cargo, Correo, FechaIngreso, Activo) VALUES
('40200001', 'Rosa Gutiérrez Lazo', 'Administrador', 'rgutierrez@novamarket.pe', '2023-03-01', 1),
('40200002', 'Martín Paredes Soto', 'Vendedor', 'mparedes@novamarket.pe', '2024-01-15', 1),
('40200003', 'Lucía Fernández Rojas', 'Vendedor', 'lfernandez@novamarket.pe', '2024-06-10', 1),
('40200004', 'Pedro Chávez Núñez', 'Vendedor', 'pchavez@novamarket.pe', '2025-02-03', 1),
('40200005', 'Sofía Ramos Cárdenas', 'Almacenero', 'sramos@novamarket.pe', '2024-09-20', 1),
('40200006', 'Andrés Liñán Prado', 'Analista', 'alinan@novamarket.pe', '2025-05-12', 1),
('40200007', 'Julio Becerra Vidal', 'Vendedor', 'jbecerra@novamarket.pe', '2023-08-07', 0);
GO

-- 15. Pedidos (45, de enero a noviembre de 2026)
--     (ClienteID, EmpleadoID, FechaPedido, Estado, Canal)
INSERT INTO dbo.Pedido (ClienteID, EmpleadoID, FechaPedido, Estado, Canal) VALUES
(10,    2, '2026-01-08', 'CONFIRMADO', 'Teléfono'),
(19,    2, '2026-01-11', 'CONFIRMADO', 'WhatsApp'),
( 1,    3, '2026-01-14', 'CONFIRMADO', 'Tienda'),
( 2,    7, '2026-01-27', 'PENDIENTE' , 'Teléfono'),
( 6, NULL, '2026-02-03', 'PENDIENTE' , 'Web'),
( 1,    2, '2026-02-12', 'CONFIRMADO', 'Teléfono'),
( 5,    7, '2026-02-17', 'PENDIENTE' , 'Teléfono'),
(15,    2, '2026-02-24', 'CONFIRMADO', 'WhatsApp'),
( 5,    4, '2026-03-06', 'PENDIENTE' , 'Teléfono'),
( 5, NULL, '2026-03-13', 'CONFIRMADO', 'Web'),
(15, NULL, '2026-03-20', 'CONFIRMADO', 'Web'),
( 8,    2, '2026-03-27', 'CONFIRMADO', 'Teléfono'),
( 1,    2, '2026-04-01', 'CONFIRMADO', 'Teléfono'),
( 4,    2, '2026-04-10', 'CONFIRMADO', 'Teléfono'),
(14,    3, '2026-04-17', 'CONFIRMADO', 'Tienda'),
( 7, NULL, '2026-04-24', 'CONFIRMADO', 'Web'),
( 2, NULL, '2026-05-03', 'CONFIRMADO', 'Web'),
(13, NULL, '2026-05-07', 'ANULADO'   , 'Web'),
(14,    4, '2026-05-15', 'CONFIRMADO', 'Tienda'),
( 6,    3, '2026-05-21', 'CONFIRMADO', 'WhatsApp'),
( 6,    2, '2026-05-31', 'CONFIRMADO', 'Teléfono'),
(16,    3, '2026-06-07', 'CONFIRMADO', 'Teléfono'),
( 4,    4, '2026-06-15', 'ANULADO'   , 'WhatsApp'),
(12,    4, '2026-06-22', 'CONFIRMADO', 'Teléfono'),
( 1,    2, '2026-06-28', 'ANULADO'   , 'WhatsApp'),
( 3, NULL, '2026-07-07', 'CONFIRMADO', 'Web'),
(15, NULL, '2026-07-11', 'ANULADO'   , 'Web'),
(13, NULL, '2026-07-20', 'CONFIRMADO', 'Web'),
( 4,    2, '2026-07-28', 'CONFIRMADO', 'Teléfono'),
( 1, NULL, '2026-08-01', 'CONFIRMADO', 'Web'),
(11, NULL, '2026-08-12', 'PENDIENTE' , 'Web'),
( 5,    4, '2026-08-16', 'CONFIRMADO', 'WhatsApp'),
(12,    4, '2026-08-25', 'CONFIRMADO', 'Teléfono'),
(14,    2, '2026-09-01', 'CONFIRMADO', 'WhatsApp'),
(15, NULL, '2026-09-06', 'CONFIRMADO', 'Web'),
(17,    2, '2026-09-15', 'CONFIRMADO', 'Teléfono'),
( 9,    4, '2026-09-24', 'PENDIENTE' , 'WhatsApp'),
(12,    4, '2026-09-30', 'CONFIRMADO', 'Tienda'),
( 1,    3, '2026-10-05', 'PENDIENTE' , 'Teléfono'),
( 9,    3, '2026-10-13', 'CONFIRMADO', 'WhatsApp'),
( 8, NULL, '2026-10-22', 'CONFIRMADO', 'Web'),
(13,    2, '2026-10-28', 'CONFIRMADO', 'Tienda'),
( 3,    2, '2026-11-03', 'PENDIENTE' , 'Tienda'),
(16,    4, '2026-11-11', 'PENDIENTE' , 'Tienda'),
( 8, NULL, '2026-11-18', 'PENDIENTE' , 'Web');
GO

-- 16. Detalle de pedidos
--     El stock actual de Producto ya refleja estas ventas.
--     (PedidoID, ProductoID, Cantidad, PrecioUnitario, Descuento %)
INSERT INTO dbo.DetallePedido (PedidoID, ProductoID, Cantidad, PrecioUnitario, Descuento) VALUES
( 1, 20,  6,    149.9,  0),
( 1, 10, 10,     24.9,  0),
( 2,  9,  3,     79.9, 10),
( 2,  4,  1,    389.0,  0),
( 3, 23,  1,    529.0,  0),
( 3,  9,  6,     79.9,  0),
( 4,  1,  5,    289.9,  5),
( 4, 20,  6,    149.9,  0),
( 5, 21,  2,     49.9,  0),
( 5, 23,  2,    529.0,  0),
( 6,  5,  3,     99.9,  0),
( 7,  4,  2,    389.0,  0),
( 7, 21,  4,     49.9,  0),
( 8, 13,  6,     89.9,  0),
( 8, 11,  3,   3199.0,  0),
( 8, 18,  2,   1499.0, 10),
( 9, 22,  3,    749.0,  0),
( 9,  7,  1,    189.0,  0),
(10,  7,  6,    189.0,  0),
(10, 13,  6,     89.9,  0),
(10,  4,  6,    389.0,  0),
(11,  4,  2,    389.0,  0),
(11, 19,  2,    549.0,  0),
(11, 13,  3,     89.9,  0),
(12,  3,  5,    459.0,  0),
(12, 13,  1,     89.9,  5),
(12,  2,  2,    119.9,  0),
(12, 15,  2,    329.0,  5),
(13, 12,  3,    599.0,  0),
(13,  8,  3,     12.9,  0),
(14,  7,  4,    189.0,  0),
(14,  2,  2,    119.9,  0),
(14,  1,  4,    289.9,  0),
(14, 15,  1,    329.0,  0),
(15,  1,  1,    289.9,  0),
(15, 11,  3,   3199.0, 10),
(15,  5,  4,     99.9,  0),
(16, 11,  3,   3199.0,  0),
(16, 10, 10,     24.9,  0),
(17, 21,  4,     49.9,  5),
(18, 24,  3,    899.0,  0),
(19,  7,  5,    189.0,  0),
(19,  6,  2,   1890.0,  0),
(20,  4,  1,    389.0,  0),
(20, 21,  3,     49.9,  0),
(21, 15,  1,    329.0,  0),
(21,  8,  7,     12.9,  0),
(22,  1,  3,    289.9,  0),
(22,  9,  1,     79.9,  0),
(22, 20,  4,    149.9,  0),
(23, 25,  2,    139.9,  0),
(23, 16,  1,    349.0,  0),
(24, 24,  1,    899.0,  0),
(24, 23,  2,    529.0, 10),
(25,  8,  2,     12.9,  0),
(25,  3,  3,    459.0,  0),
(25,  7,  2,    189.0,  0),
(25, 24,  2,    899.0,  0),
(26, 22,  3,    749.0,  0),
(26,  3,  2,    459.0,  0),
(27, 20,  2,    149.9,  0),
(28, 10, 10,     24.9,  0),
(28, 22,  2,    749.0,  0),
(29, 16,  1,    349.0,  5),
(29, 21,  6,     49.9,  0),
(29, 18,  2,   1499.0,  5),
(30,  5,  1,     99.9,  5),
(31, 21,  5,     49.9,  0),
(31,  9,  3,     79.9,  0),
(32,  2,  1,    119.9,  5),
(33, 22,  3,    749.0, 10),
(33, 15,  5,    329.0,  0),
(34, 15,  4,    329.0,  0),
(35, 24,  2,    899.0, 10),
(36,  6,  3,   1890.0,  0),
(36, 12,  2,    599.0,  0),
(37, 22,  3,    749.0,  0),
(38,  1,  2,    289.9,  0),
(38, 12,  2,    599.0,  0),
(39, 18,  3,   1499.0,  0),
(39, 22,  3,    749.0,  5),
(40, 13,  5,     89.9,  0),
(41, 12,  1,    599.0,  0),
(41,  6,  1,   1890.0,  5),
(42, 19,  3,    549.0, 10),
(43, 21,  6,     49.9,  5),
(43,  6,  2,   1890.0,  0),
(44,  1,  3,    289.9,  0),
(44, 22,  2,    749.0,  0),
(44, 20,  4,    149.9,  0),
(44,  2,  3,    119.9,  0),
(45, 16,  3,    349.0,  0),
(45,  7,  2,    189.0,  0),
(45, 21,  5,     49.9,  0);
GO

-- 17. Pagos
--     (PedidoID, FechaPago, Monto, Metodo)
INSERT INTO dbo.Pago (PedidoID, FechaPago, Monto, Metodo) VALUES
( 1, '2026-01-08',   1148.40, 'Transferencia'),
( 2, '2026-01-11',    604.73, 'Transferencia'),
( 3, '2026-01-14',   1008.40, 'Transferencia'),
( 4, '2026-01-27',    682.93, 'Transferencia'),
( 6, '2026-02-12',    299.70, 'Yape'),
( 8, '2026-02-24',   6417.30, 'Tarjeta'),
(10, '2026-03-13',   4007.40, 'Transferencia'),
(11, '2026-03-20',   2145.70, 'Efectivo'),
(12, '2026-03-27',   1947.19, 'Transferencia'),
(12, '2026-04-03',   1298.12, 'Transferencia'),
(13, '2026-04-01',   1835.70, 'Transferencia'),
(14, '2026-04-10',   2484.40, 'Efectivo'),
(15, '2026-04-17',   9326.80, 'Transferencia'),
(16, '2026-04-24',   9846.00, 'Efectivo'),
(17, '2026-05-03',     94.81, 'Tarjeta'),
(19, '2026-05-15',   4725.00, 'Transferencia'),
(20, '2026-05-21',    538.70, 'Tarjeta'),
(21, '2026-05-31',    419.30, 'Tarjeta'),
(22, '2026-06-07',   1549.20, 'Tarjeta'),
(24, '2026-06-22',   1110.72, 'Transferencia'),
(24, '2026-06-29',    740.48, 'Transferencia'),
(26, '2026-07-07',   3165.00, 'Efectivo'),
(28, '2026-07-20',   1747.00, 'Transferencia'),
(29, '2026-07-28',   1739.52, 'Efectivo'),
(30, '2026-08-01',     94.91, 'Tarjeta'),
(32, '2026-08-16',    113.91, 'Transferencia'),
(33, '2026-08-25',   2200.38, 'Transferencia'),
(33, '2026-09-01',   1466.92, 'Transferencia'),
(34, '2026-09-01',   1316.00, 'Transferencia'),
(35, '2026-09-06',   1618.20, 'Tarjeta'),
(36, '2026-09-15',   3434.00, 'Efectivo'),
(38, '2026-09-30',   1777.80, 'Transferencia'),
(40, '2026-10-13',    449.50, 'Yape'),
(41, '2026-10-22',   2394.50, 'Transferencia'),
(42, '2026-10-28',   1482.30, 'Efectivo'),
(44, '2026-11-11',    998.10, 'Efectivo');
GO

/* ============================================================
   VERIFICACIÓN DE LA CARGA
   ============================================================ */

-- 18. Filas por tabla
SELECT 'Categoria' AS Tabla, COUNT(*) AS Filas FROM dbo.Categoria
UNION ALL SELECT 'Proveedor',       COUNT(*) FROM dbo.Proveedor
UNION ALL SELECT 'Producto',        COUNT(*) FROM dbo.Producto
UNION ALL SELECT 'Cliente',         COUNT(*) FROM dbo.Cliente
UNION ALL SELECT 'Empleado',        COUNT(*) FROM dbo.Empleado
UNION ALL SELECT 'Pedido',          COUNT(*) FROM dbo.Pedido
UNION ALL SELECT 'DetallePedido',   COUNT(*) FROM dbo.DetallePedido
UNION ALL SELECT 'Pago',            COUNT(*) FROM dbo.Pago;

-- 19. Resumen de cada pedido: total, pagado y saldo
SELECT p.PedidoID, c.Nombre AS Cliente, p.FechaPedido, p.Estado, p.Canal,
       ISNULL(e.Nombre, '(Web)') AS Vendedor,
       t.Total,
       ISNULL(pg.Pagado, 0)           AS Pagado,
       t.Total - ISNULL(pg.Pagado, 0) AS Saldo
FROM dbo.Pedido AS p
JOIN dbo.Cliente AS c ON c.ClienteID = p.ClienteID
LEFT JOIN dbo.Empleado AS e ON e.EmpleadoID = p.EmpleadoID
CROSS APPLY (SELECT CAST(SUM(d.Cantidad * d.PrecioUnitario * (1 - d.Descuento / 100)) AS DECIMAL(10,2)) AS Total
             FROM dbo.DetallePedido AS d WHERE d.PedidoID = p.PedidoID) AS t
OUTER APPLY (SELECT SUM(x.Monto) AS Pagado
             FROM dbo.Pago AS x WHERE x.PedidoID = p.PedidoID) AS pg
ORDER BY p.PedidoID;

-- 20. Productos con su situación de stock
SELECT pr.ProductoID, pr.Nombre, ca.Nombre AS Categoria, pv.RazonSocial AS Proveedor,
       pr.PrecioLista, pr.Stock, pr.StockMinimo, pr.Activo,
       CASE
           WHEN pr.Activo = 0 THEN 'Inactivo'
           WHEN pr.Stock = 0 THEN 'Agotado'
           WHEN pr.Stock <= pr.StockMinimo THEN 'Reponer'
           ELSE 'OK'
       END AS Situacion
FROM dbo.Producto AS pr
JOIN dbo.Categoria AS ca ON ca.CategoriaID = pr.CategoriaID
JOIN dbo.Proveedor AS pv ON pv.ProveedorID = pr.ProveedorID
ORDER BY pr.ProductoID;
GO
