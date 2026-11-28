/* ============================================================================
   PA4 - NovaMarket
   Por: María Fernanda León Calta´na
   Control de acceso basado en roles (RBAC) con autenticación mixta,
   permisos mínimos y pruebas de validación.
   ============================================================================ */

use PA4_NovaMarket;
go

/*  -----------------------------------------------------------------------------
   SECCIÓN 1: LIMPIEZA PREVENTIVA (IDEMPOTENCIA)
   Nos permite volver a ejecutar todo el script con F5 sin errores de duplicidad.
    ---------------------------------------------------------------------------- */
PRINT '/// INICIO DE LIMPIEZA PREVENTIVA DE SEGURIDAD ///';

-- Se eliminan los usuarios de bbdd si existen
IF USER_ID('usr_admin_rosa')      IS NOT NULL DROP USER usr_admin_rosa;
IF USER_ID('usr_vendedor_martin') IS NOT NULL DROP USER usr_vendedor_martin;
IF USER_ID('usr_almacen_sofia')   IS NOT NULL DROP USER usr_almacen_sofia;
IF USER_ID('usr_analista_andres') IS NOT NULL DROP USER usr_analista_andres;
GO

-- Eliminamos roles de bbdd si existen
IF DATABASE_PRINCIPAL_ID('rol_admin')      IS NOT NULL DROP ROLE rol_admin;
IF DATABASE_PRINCIPAL_ID('rol_vendedor')   IS NOT NULL DROP ROLE rol_vendedor;
IF DATABASE_PRINCIPAL_ID('rol_almacenero') IS NOT NULL DROP ROLE rol_almacenero;
IF DATABASE_PRINCIPAL_ID('rol_analista')   IS NOT NULL DROP ROLE rol_analista;
GO

-- Eliminamos inicios de sesión al nivel de servidor
USE master;
GO
IF EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'login_admin_rosa')      DROP LOGIN login_admin_rosa;
IF EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'login_vendedor_martin') DROP LOGIN login_vendedor_martin;
IF EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'login_almacen_sofia')   DROP LOGIN login_almacen_sofia;
IF EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'login_analista_andres') DROP LOGIN login_analista_andres;
GO

/* -----------------------------------------------------------------------------------------------
   SECCIÓN 2: AUTENTICACIÓN DE SQL SERVER
   Se habilita el Modo Mixto y usamos credenciales genéricas de laboratorio (no datos reales).
   ----------------------------------------------------------------------------------------------- */
PRINT ' /// CREANDO LOGINS EN EL SERVIDOR... ///' ;

CREATE LOGIN login_admin_rosa      WITH PASSWORD = N'AdminNova2026$',    DEFAULT_DATABASE = PA4_NovaMarket, CHECK_POLICY = ON;
CREATE LOGIN login_vendedor_martin WITH PASSWORD = N'VentaNova2026$',    DEFAULT_DATABASE = PA4_NovaMarket, CHECK_POLICY = ON;
CREATE LOGIN login_almacen_sofia   WITH PASSWORD = N'AlmacenNova2026$',  DEFAULT_DATABASE = PA4_NovaMarket, CHECK_POLICY = ON;
CREATE LOGIN login_analista_andres WITH PASSWORD = N'AnalistaNova2026$', DEFAULT_DATABASE = PA4_NovaMarket, CHECK_POLICY = ON;
GO

use PA4_NovaMarket;
go

/* -------------------------------------------------------------------------
   SECCIÓN 3: CREACIÓN DE ROLES DE BASE DE DATOS (PERFILES OPERATIVOS)
   Alineados exactamente con los cargos de la tabla dbo.Empleado.
*/


print  '/// CREANDO ROLES PERSONALIZADOS EN PA4_NovaMarket... ///';
CREATE ROLE rol_admin;
CREATE ROLE rol_vendedor;
CREATE ROLE rol_almacenero;
CREATE ROLE rol_analista;
go

/* ---------------------------------------------------------------------------------------------
   SECCIÓN 4: ASIGNACIÓN GRANULAR DE PERMISOS (DCL: GRANT / DENY)
   --------------------------------------------------------------------------------------------- */
PRINT ' /// SE APLICA LA MATRIZ DE PERMISOS... ///';

--ROL ADMINISTRADOR (Control total sobre el esquema dbo)
GRANT CONTROL ON SCHEMA::dbo TO rol_admin;
GO

--ROL VENDEDOR (Opera clientes, pedidos y pagos; sin acceso a RRHH ni borrados)
GRANT SELECT                 ON dbo.Categoria     TO rol_vendedor;
GRANT SELECT                 ON dbo.Producto      TO rol_vendedor;
GRANT SELECT, INSERT, UPDATE ON dbo.Cliente       TO rol_vendedor;
GRANT SELECT, INSERT, UPDATE ON dbo.Pedido        TO rol_vendedor;
GRANT SELECT, INSERT, UPDATE ON dbo.DetallePedido TO rol_vendedor;
GRANT SELECT, INSERT         ON dbo.Pago          TO rol_vendedor;

DENY DELETE ON dbo.Cliente  TO rol_vendedor;
DENY DELETE ON dbo.Pedido   TO rol_vendedor;
DENY SELECT ON dbo.Empleado TO rol_vendedor;
GO

--ROL ALMACENERO (Gestiona stock y proveedores; no altera precios ni ve pagos)
GRANT SELECT                 ON dbo.Categoria     TO rol_almacenero;
GRANT SELECT                 ON dbo.Proveedor     TO rol_almacenero;
GRANT SELECT                 ON dbo.DetallePedido TO rol_almacenero;
GRANT SELECT, INSERT         ON dbo.Producto      TO rol_almacenero;
GRANT UPDATE (Stock, StockMinimo, Activo) ON dbo.Producto TO rol_almacenero;

DENY UPDATE (PrecioCosto, PrecioLista) ON dbo.Producto TO rol_almacenero;
DENY SELECT ON dbo.Cliente  TO rol_almacenero;
DENY SELECT ON dbo.Pago     TO rol_almacenero;
GO

--ROL ANALISTA (Solo lectura global para reportes y BI; cero escritura)
GRANT SELECT ON SCHEMA::dbo TO rol_analista;
DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo TO rol_analista;
GO

/* -------------------------------------------------------------
   SECCIÓN 5: CREACIÓN DE USUARIOS DE BD Y VINCULACIÓN A ROLES
   ----------------------------------------------------------- */

print '/// CREANDO USUARIOS DE BASE DE DATOS Y ASIGNANDO ROLES... ///';

CREATE USER usr_admin_rosa      FOR LOGIN login_admin_rosa;
CREATE USER usr_vendedor_martin FOR LOGIN login_vendedor_martin;
CREATE USER usr_almacen_sofia   FOR LOGIN login_almacen_sofia;
CREATE USER usr_analista_andres FOR LOGIN login_analista_andres;
GO



ALTER ROLE rol_admin      ADD MEMBER usr_admin_rosa;
ALTER ROLE rol_vendedor   ADD MEMBER usr_vendedor_martin;
ALTER ROLE rol_almacenero ADD MEMBER usr_almacen_sofia;
ALTER ROLE rol_analista   ADD MEMBER usr_analista_andres;
GO

/* ------------------------------------------------------------------
   SECCIÓN 6: Verificamos Metadatos
   ------------------------------------------------------------------ */

SELECT 
    r.name AS Rol_BaseDatos,
    u.name AS Usuario_BD,
    l.name AS Login_Servidor,
    l.type_desc AS Tipo_Autenticacion

FROM sys.database_role_members rm
JOIN sys.database_principals r ON rm.role_principal_id = r.principal_id
JOIN sys.database_principals u ON rm.member_principal_id = u.principal_id
JOIN sys.server_principals l   ON u.sid = l.sid

WHERE r.name LIKE 'rol_%'

ORDER BY r.name;

GO

/* --------------------------------------------
   SECCIÓN 7: ÉXITOS Y BLOQUEOS CONTROLADOS
    --------------------------------------------*/

PRINT '---------------------------------------------------';
PRINT 'PRUEBA 1: PERFIL DEL VENDEDOR (usr_vendedor_martin)';
PRINT '---------------------------------------------------';
EXECUTE AS USER = 'usr_vendedor_martin';

--operación PERMITIDA: Registrando abono en pago

BEGIN TRY
    INSERT INTO dbo.Pago (PedidoID, FechaPago, Monto, Metodo)
    VALUES (5, CAST(GETDATE() AS DATE), 50.00, 'Yape');
    PRINT '[OK - PERMITIDO] El vendedor registró el pago correctamente.';
END TRY


BEGIN CATCH
    PRINT '[ERROR INESPERADO] ' + ERROR_MESSAGE();
END CATCH;

--Operación DENEGADA: Intentar consultar datos privados de Empleados

BEGIN TRY
    EXEC('SELECT TOP 1 * FROM dbo.Empleado');
    PRINT '[ALERTA] El vendedor pudo leer Empleado.';
END TRY
BEGIN CATCH
    PRINT '[BLOQUEO EXITOSO - DENY] ' + ERROR_MESSAGE();
END CATCH;

REVERT;
GO


PRINT '---------------------------------------------------';
PRINT 'PRUEBA 2: PERFIL ALMACENERO (usr_almacen_sofia)';
PRINT '-----------------------------------------------------';
EXECUTE AS USER = 'usr_almacen_sofia';

--Operación PERMITIDA: 
--Actualizando stock de un producto
BEGIN TRY
    UPDATE dbo.Producto SET Stock = 10 WHERE ProductoID = 2;
    PRINT '[OK - PERMITIDO] El almacenero actualizó el stock del ProductoID = 2.';
END TRY
BEGIN CATCH
    PRINT '[ERROR INESPERADO] ' + ERROR_MESSAGE();
END CATCH;



--Operación DENEGADA:
--Intentar alterar el PrecioLista del producto


BEGIN TRY
    EXEC('UPDATE dbo.Producto SET PrecioLista = 10.00 WHERE ProductoID = 2');
    PRINT '[ALERTA] El almacenero modificó precios.';

END TRY
BEGIN CATCH
    PRINT '[BLOQUEO EXITOSO - DENY] ' + ERROR_MESSAGE();
END CATCH;

REVERT;
GO

PRINT '-----------------------------------------------';
PRINT 'PRUEBA 3: PERFIL ANALISTA (usr_analista_andres)';
PRINT '-----------------------------------------------';
EXECUTE AS USER = 'usr_analista_andres';

-- 3A. Operación PERMITIDA: Consultar indicadores de ventas
BEGIN TRY
    DECLARE @TotalVentas DECIMAL(10,2);
    SELECT @TotalVentas = SUM(Monto) FROM dbo.Pago;
    PRINT '[OK - PERMITIDO] El analista consultó el total recaudado: S/ ' + CAST(@TotalVentas AS VARCHAR(20));
END TRY
BEGIN CATCH
    PRINT '[ERROR INESPERADO] ' + ERROR_MESSAGE();
END CATCH;

-- 3B. Operación DENEGADA: Intentar anular un pedido (escritura)
BEGIN TRY
    EXEC('UPDATE dbo.Pedido SET Estado = ''ANULADO'' WHERE PedidoID = 5');
    PRINT '[ALERTA] El analista modificó un pedido.';
END TRY


BEGIN CATCH
    PRINT '[BLOQUEO EXITOSO - DENY] ' + ERROR_MESSAGE();
END CATCH;

REVERT;
go


PRINT '-------------------------------------------------------------------';
PRINT 'PRUEBA 4: PERFIL ADMINISTRADOR (usr_admin_rosa) - LIMPIEZA DE TEST';
PRINT '-------------------------------------------------------------------';

EXECUTE AS USER = 'usr_admin_rosa';

--Operación PERMITIDA: Eliminar el pago de prueba y restaurar stock original
BEGIN TRY
    DELETE FROM dbo.Pago WHERE PedidoID = 5 AND Monto = 50.00;
    UPDATE dbo.Producto SET Stock = 3 WHERE ProductoID = 2;
    PRINT '[OK - PERMITIDO] El administrador revirtió los datos de prueba sin restricciones.';
END TRY
BEGIN CATCH
    PRINT '[ERROR INESPERADO] ' + ERROR_MESSAGE();
END CATCH;

REVERT;
GO


/* -------------------------------------------------
                     JUSTIFICACIÓN 
   -------------------------------------------------
En primera instancia, escogimos el modo mixto entre Windows 
y SQL Server para dividir la administración local del servidor 
de los accesos de la empresa. De esta forma, se gestioanrá cuentas 
independientes del sistema operativo para aplicaciones o terminales 
compartidas. Debido a la dificultad de mantenimiento, no se recomienda 
asignar permisos individuales para caeda usuario. Es así como creamos 
4 roles alineados a los cargos reales de dbo.Empleado (rol_admin, 
rol_vendedor, rol_almacenero y rol_analista). 

Mediante sentencias DCL cada trabajador solo accederá a lo necesario
evitando errores de digitación manual o borrados accidentales.

Además, validamos con EXECUTE AS USER y TRY/CATCH porque así se demuestran 
las operacioens autorizadas como los bloqueos efectivos del motor cuando un
perfil intenta ejecutar una acción fuera de su alcance.

Mientras los logins y roles controlan QUIÉN ingresa y QUÉ puede hacer, 
las claves maestras (SMK y DMK), las claves simétricas/asimétricas y
los certificados digitales protegen los datos en reposo y en tránsito (SSL/TLS),
además de permitir la firma segura de módulos T-SQL. */

  