/* ============================================================
   PA4 - Actividad 2: Funciones Escalares y de Tipo Tabla
   Curso: Programación Avanzada de Base de Datos (30627)
   Base de datos: PA4_NovaMarket
   ============================================================ */

USE PA4_NovaMarket;
GO

/* ============================================================
   1. FUNCIÓN ESCALAR: Calcular el total de un pedido
   Recibe el número de pedido y devuelve un solo valor: la suma de
   sus líneas aplicando el descuento de cada una.
   ============================================================ */
IF OBJECT_ID('dbo.fn_TotalPedido', 'FN') IS NOT NULL
    DROP FUNCTION dbo.fn_TotalPedido;
GO

CREATE FUNCTION dbo.fn_TotalPedido (@PedidoID INT)
RETURNS DECIMAL(10,2)
AS
BEGIN
    DECLARE @Total DECIMAL(10,2);

    SELECT @Total = SUM(Cantidad * PrecioUnitario * (1 - Descuento / 100))
    FROM dbo.DetallePedido
    WHERE PedidoID = @PedidoID;

    RETURN ISNULL(@Total, 0);
END;
GO

-- Pruebas de consumo de la función escalar
-- 1. Total de un pedido específico
SELECT dbo.fn_TotalPedido(1) AS TotalPedido1;

-- 2. Usada en el SELECT: total de cada pedido confirmado
SELECT PedidoID,
       dbo.fn_TotalPedido(PedidoID) AS TotalCalculado
FROM dbo.Pedido
WHERE Estado = 'CONFIRMADO'
ORDER BY PedidoID;

-- 3. Usada en el WHERE: pedidos confirmados que superan los S/ 3000
SELECT PedidoID, FechaPedido,
       dbo.fn_TotalPedido(PedidoID) AS Total
FROM dbo.Pedido
WHERE Estado = 'CONFIRMADO'
  AND dbo.fn_TotalPedido(PedidoID) > 3000
ORDER BY Total DESC;
GO

/* ============================================================
   2. FUNCIÓN DE TIPO TABLA: Productos con stock bajo
   No recibe parámetros y devuelve un conjunto de filas: los
   productos activos cuyo stock está en el mínimo o por debajo.
   ============================================================ */
IF OBJECT_ID('dbo.fn_ProductosBajoStock', 'IF') IS NOT NULL
    DROP FUNCTION dbo.fn_ProductosBajoStock;
GO

CREATE FUNCTION dbo.fn_ProductosBajoStock ()
RETURNS TABLE
AS
RETURN
(
    SELECT p.ProductoID,
           p.Nombre AS Producto,
           c.Nombre AS Categoria,
           pr.ProveedorID,
           pr.RazonSocial AS Proveedor,
           p.Stock,
           p.StockMinimo,
           (p.StockMinimo - p.Stock) AS Faltante,
           p.PrecioLista
    FROM dbo.Producto p
    INNER JOIN dbo.Categoria c ON c.CategoriaID = p.CategoriaID
    INNER JOIN dbo.Proveedor pr ON pr.ProveedorID = p.ProveedorID
    WHERE p.Activo = 1
      AND p.Stock <= p.StockMinimo
);
GO

-- Pruebas de consumo de la función de tabla
-- 1. Listado general (se usa en el FROM como si fuera una tabla)
SELECT * FROM dbo.fn_ProductosBajoStock()
ORDER BY Faltante DESC;
GO

-- 2. Consulta combinada con otra tabla: datos de contacto del proveedor
--    para pedir la reposición
SELECT f.Producto, f.Faltante, p.RazonSocial, p.Telefono, p.Ciudad
FROM dbo.fn_ProductosBajoStock() AS f
INNER JOIN dbo.Proveedor AS p ON p.ProveedorID = f.ProveedorID
ORDER BY f.Faltante DESC;
GO

/* ============================================================
   3. COMPARACIÓN: FUNCIÓN ESCALAR VS. FUNCIÓN DE TIPO TABLA

   Qué devuelve
     - Escalar (fn_TotalPedido): un solo valor (DECIMAL), el total
       de un pedido.
     - Tipo tabla (fn_ProductosBajoStock): un conjunto de filas y
       columnas, la lista de productos por reponer.

   Dónde se usa
     - Escalar: en el SELECT, WHERE u ORDER BY, igual que una columna
       calculada o una función del sistema como GETDATE().
     - Tipo tabla: en el FROM, como si fuera una tabla. Se le puede
       aplicar WHERE, ORDER BY y JOIN con otras tablas.

   Cómo se ejecuta
     - Escalar: se ejecuta una vez por cada fila de la consulta. En la
       prueba 2 se ejecutó una vez por cada pedido confirmado; con
       muchas filas eso la vuelve lenta.
     - Tipo tabla en línea (RETURNS TABLE con un solo SELECT): SQL
       Server la integra a la consulta que la llama, como una vista,
       así que se resuelve en conjunto y no fila por fila.

   Cuándo conviene cada una
     - Escalar: cuando se necesita un cálculo que se repite en varias
       consultas y devuelve un dato puntual (un total, un saldo, un
       margen). Así la fórmula del total se escribe una sola vez.
     - Tipo tabla: cuando se necesita un mismo conjunto de resultados
       en varios reportes y además combinarlo con otras tablas, como
       la lista de productos por reponer cruzada con los proveedores.
       Se diferencia de una vista en que puede recibir parámetros.
   ============================================================ */
