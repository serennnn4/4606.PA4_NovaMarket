/* ============================================================
   PA4 - Actividad 1: Automatización mediante desencadenantes
   Curso: Programación Avanzada de Base de Datos (30627)
   Base de datos: PA4_NovaMarket
   ============================================================ */

USE PA4_NovaMarket;
GO

-- Limpieza: elimina el trigger de una versión anterior de este script
-- (validaba el precio de lista) por si quedó creado en la base.
IF OBJECT_ID('dbo.trg_Producto_ValidaPrecio', 'TR') IS NOT NULL
    DROP TRIGGER dbo.trg_Producto_ValidaPrecio;
GO

/* ============================================================
   PRIMER TRIGGER: cambios en la ciudad de un cliente
   si la ciudad de un cliente cambia, guarda en AuditoriaCliente 
   el cliente, la ciudad anterior, la ciudad nueva, la fecha 
   y hora, y el usuario que hizo el cambio.
   ============================================================ */
IF OBJECT_ID('dbo.AuditoriaCliente', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.AuditoriaCliente (
        AuditoriaID    INT IDENTITY(1,1) PRIMARY KEY,
        ClienteID      INT          NOT NULL,
        CiudadAnterior VARCHAR(50)  NOT NULL,
        CiudadNueva    VARCHAR(50)  NOT NULL,
        Fecha          DATETIME     NOT NULL DEFAULT GETDATE(),
        Usuario        SYSNAME      NOT NULL DEFAULT SUSER_SNAME()
    );
END;
GO

CREATE OR ALTER TRIGGER trg_Cliente_CambioCiudad
ON dbo.Cliente
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.AuditoriaCliente (ClienteID, CiudadAnterior, CiudadNueva)
    SELECT  d.ClienteID,
            d.Ciudad,                      
            i.Ciudad                       
    FROM deleted  AS d
    INNER JOIN inserted AS i
            ON i.ClienteID = d.ClienteID   
    WHERE d.Ciudad <> i.Ciudad;           
END;
GO

-- Prueba A: un cliente (se deshace con ROLLBACK para no ensuciar la base)
BEGIN TRAN;
    UPDATE dbo.Cliente SET Ciudad = 'Cusco' WHERE ClienteID = 1;
    SELECT * FROM dbo.AuditoriaCliente;   
ROLLBACK TRAN;
GO

-- Prueba B: varios a la vez (todos los de Lima en una sola instrucción)
BEGIN TRAN;
    UPDATE dbo.Cliente SET Ciudad = 'Trujillo' WHERE Ciudad = 'Lima';
    SELECT * FROM dbo.AuditoriaCliente;   
ROLLBACK TRAN;
GO

-- Comprobación: la auditoría y los clientes quedaron como estaban
SELECT * FROM dbo.AuditoriaCliente;
GO

/* ============================================================
   SEGUNDO TRIGGER: descontar stock al vender
   revisa si hay stock suficiente en Producto. Si alcanza, 
   descuenta la cantidad vendida. Si no alcanza, cancela la 
   operación con ROLLBACK y muestra el error "Stock insuficiente"
   ============================================================ */

CREATE OR ALTER TRIGGER trg_Detalle_DescuentaStock
ON dbo.DetallePedido
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM (SELECT ProductoID, SUM(Cantidad) AS TotalPedido
                     FROM inserted
                     GROUP BY ProductoID) AS x
               INNER JOIN dbo.Producto AS p
                       ON p.ProductoID = x.ProductoID
               WHERE p.Stock < x.TotalPedido)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50002, 'Stock insuficiente: no se puede registrar el detalle del pedido.', 1;
    END;

    UPDATE p
    SET    p.Stock = p.Stock - x.TotalPedido
    FROM   dbo.Producto AS p
    INNER JOIN (SELECT ProductoID, SUM(Cantidad) AS TotalPedido
                FROM inserted
                GROUP BY ProductoID) AS x
            ON x.ProductoID = p.ProductoID;
END;
GO

/* ------------------------------------------------------------
   PRUEBAS DE APLICACIÓN
   Datos de partida: Producto 1 (Router) tiene Stock = 40
                     Producto 6 (Firewall UTM) tiene Stock = 1
   ------------------------------------------------------------ */

-- Prueba A: venta VÁLIDA de 5 routers (el stock debe bajar de 40 a 35)
BEGIN TRAN;
    SELECT ProductoID, Nombre, Stock AS StockAntes
    FROM dbo.Producto WHERE ProductoID = 1;

    INSERT INTO dbo.DetallePedido (PedidoID, ProductoID, Cantidad, PrecioUnitario, Descuento)
    VALUES (1, 1, 5, 289.90, 0);

    SELECT ProductoID, Nombre, Stock AS StockDespues
    FROM dbo.Producto WHERE ProductoID = 1;
ROLLBACK TRAN;
GO

-- Prueba B: varias filas en UN solo INSERT (router y firewall, 1 unidad c/u)
BEGIN TRAN;
    INSERT INTO dbo.DetallePedido (PedidoID, ProductoID, Cantidad, PrecioUnitario, Descuento)
    VALUES (1, 1, 1, 289.90, 0),
           (1, 6, 1, 1890.00, 0);

    SELECT ProductoID, Nombre, Stock
    FROM dbo.Producto WHERE ProductoID IN (1, 6);   -- 39 y 0
ROLLBACK TRAN;
GO

-- Prueba C: venta INVÁLIDA: 5 firewalls cuando solo hay 1 en stock.
-- El trigger hace ROLLBACK y lanza el error; el TRY/CATCH lo captura
-- para que el script continúe hasta el SELECT de evidencia.
BEGIN TRY
    BEGIN TRAN;
        INSERT INTO dbo.DetallePedido (PedidoID, ProductoID, Cantidad, PrecioUnitario, Descuento)
        VALUES (1, 6, 5, 1890.00, 0);
    COMMIT TRAN;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    PRINT 'Error capturado: ' + ERROR_MESSAGE();
END CATCH;
GO

-- Evidencia: el stock quedó intacto y no se guardó el detalle rechazado
SELECT ProductoID, Nombre, Stock
FROM dbo.Producto
WHERE ProductoID IN (1, 6);

SELECT * FROM dbo.DetallePedido WHERE PedidoID = 1;
GO

/* ============================================================
   JUSTIFICACIÓN

   Primer trigger (auditoría de ciudad): ¿por qué un trigger?
   - El registro se hace solo, en el mismo momento del UPDATE. No
     depende de que la aplicación o la persona que modifica al cliente
     se acuerde de guardar el cambio, así que nadie se lo puede saltar.
   - Solo el trigger tiene acceso a las tablas deleted (valor anterior)
     e inserted (valor nuevo) al mismo tiempo, que es justo lo que se
     necesita para guardar la ciudad antes y después del cambio.
   - Funciona igual si se modifica un cliente o muchos a la vez
     (prueba B), porque trabaja con todas las filas de inserted/deleted.

   Segundo trigger (descuento de stock): ¿por qué un trigger y no un CHECK?
   - Un CHECK solo mira la fila que se está insertando. Aquí la regla
     cruza DOS tablas: al insertar en DetallePedido hay que leer y
     modificar Producto. Eso un CHECK no puede hacerlo.
   - Al estar en la base de datos, el stock se descuenta siempre,
     venga el INSERT de la tienda, la web o WhatsApp.
   - Si no hay stock suficiente, se rechaza toda la operación con un
     mensaje claro.
   ============================================================ */
