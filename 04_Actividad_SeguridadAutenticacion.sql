/* ----------------------------------------------------------------------------
  Actividad 4 - Autenticación, Usuarios, Roles y Seguridad
  Por: María Fernanda León Catalán & Luigui Alva Sánchez
  Implementación unificada de control de acceso basado en roles bajo Autenticación Mixta,
  aplicando el principio de mínimo privilegio, objetos criptográficos
  y pruebas de validaciónreversibles.
   ---------------------------------------------------------------------------- */

USE master;
GO

/* ----------------------------------------------------------------------------
   SECCIÓN 0: VERIFICACIÓN DEL MODO DE AUTENTICACIÓN DE LA INSTANCIA
   Nota: Para conectar directamente con logins SQL debe estar activo el Modo Mixto.
   (SSMS > Clic derecho en instancia > Propiedades > Seguridad > Modo Mixto)
   ---------------------------------------------------------------------------- */
PRINT '>>> VERIFICANDO MODO DE AUTENTICACIÓN DEL SERVIDOR...';

SELECT CASE SERVERPROPERTY('IsIntegratedSecurityOnly')
           WHEN 1 THEN 'Solo Windows: activar Modo Mixto y reiniciar el servicio para logins SQL'
           ELSE 'Modo Mixto activo (Windows + SQL Server)'
       END AS Estado_Autenticacion;
GO

/* ----------------------------------------------------------------------------
   SECCIÓN 1: LIMPIEZA PREVENTIVA (IDEMPOTENCIA)
   Permite re-ejecutar todo el script con F5 sin errores de duplicidad.
   ---------------------------------------------------------------------------- */
PRINT '>>> INICIANDO LIMPIEZA PREVENTIVA DE SEGURIDAD...';

USE PA4_NovaMarket;
GO

-- 1.1 Eliminar usuarios de base de datos si existen
IF USER_ID('usr_admin_rosa')      IS NOT NULL DROP USER usr_admin_rosa;
IF USER_ID('usr_vendedor_martin') IS NOT NULL DROP USER usr_vendedor_martin;
IF USER_ID('usr_almacen_sofia')   IS NOT NULL DROP USER usr_almacen_sofia;
IF USER_ID('usr_analista_andres') IS NOT NULL DROP USER usr_analista_andres;
GO

-- 1.2 Eliminar roles personalizados si existen (incluye variantes de nombres)
IF DATABASE_PRINCIPAL_ID('rol_admin')       IS NOT NULL DROP ROLE rol_admin;
IF DATABASE_PRINCIPAL_ID('rol_vendedor')    IS NOT NULL DROP ROLE rol_vendedor;
IF DATABASE_PRINCIPAL_ID('rol_ventas')      IS NOT NULL DROP ROLE rol_ventas;
IF DATABASE_PRINCIPAL_ID('rol_almacenero')  IS NOT NULL DROP ROLE rol_almacenero;
IF DATABASE_PRINCIPAL_ID('rol_almacen')     IS NOT NULL DROP ROLE rol_almacen;
IF DATABASE_PRINCIPAL_ID('rol_analista')    IS NOT NULL DROP ROLE rol_analista;
IF DATABASE_PRINCIPAL_ID('rol_analista_bi') IS NOT NULL DROP ROLE rol_analista_bi;
GO

-- 1.3 Eliminar objetos criptográficos de prueba si existen
IF EXISTS (SELECT 1 FROM sys.symmetric_keys WHERE name = 'sk_NovaMarket')
    DROP SYMMETRIC KEY sk_NovaMarket;
IF EXISTS (SELECT 1 FROM sys.certificates WHERE name = 'cert_NovaMarket')
    DROP CERTIFICATE cert_NovaMarket;
IF EXISTS (SELECT 1 FROM sys.symmetric_keys WHERE name = '##MS_DatabaseMasterKey##')
    DROP MASTER KEY;
GO

-- 1.4 Eliminar inicios de sesión (Logins) a nivel de servidor
USE master;
GO
IF EXISTS (SELECT 1 FROM sys.server_principals 
    WHERE name = 'login_admin_rosa')  
        DROP LOGIN login_admin_rosa;
IF EXISTS (SELECT 1 FROM sys.server_principals 
    WHERE name = 'login_vendedor_martin') 
        DROP LOGIN login_vendedor_martin;
IF EXISTS (SELECT 1 FROM sys.server_principals 
    WHERE name = 'login_almacen_sofia')   
        DROP LOGIN login_almacen_sofia;
IF EXISTS (SELECT 1 FROM sys.server_principals  
    WHERE name = 'login_analista_andres')
        DROP LOGIN login_analista_andres;
GO

/* ----------------------------------------------------------------------------
   SECCIÓN 2: CREACIÓN DE INICIOS DE SESIÓN (LOGINS DE SQL SERVER)
   Nota de seguridad: Se usan credenciales genéricas de laboratorio (no datos reales).
   ---------------------------------------------------------------------------- */
PRINT '>>> CREANDO INICIOS DE SESIÓN (LOGINS) EN EL SERVIDOR...';

CREATE LOGIN login_admin_rosa      WITH PASSWORD = N'AdminNova2026$',    DEFAULT_DATABASE = PA4_NovaMarket, CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;
CREATE LOGIN login_vendedor_martin WITH PASSWORD = N'VentaNova2026$',    DEFAULT_DATABASE = PA4_NovaMarket, CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;
CREATE LOGIN login_almacen_sofia   WITH PASSWORD = N'AlmacenNova2026$',  DEFAULT_DATABASE = PA4_NovaMarket, CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;
CREATE LOGIN login_analista_andres WITH PASSWORD = N'AnalistaNova2026$', DEFAULT_DATABASE = PA4_NovaMarket, CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;
GO

USE PA4_NovaMarket;
GO

/* ----------------------------------------------------------------------------
   SECCIÓN 3: CREACIÓN DE ROLES DE BASE DE DATOS (PERFILES OPERATIVOS)
   Alineados directamente con los cargos de la tabla dbo.Empleado.
   ---------------------------------------------------------------------------- */
PRINT '>>> CREANDO ROLES PERSONALIZADOS EN PA4_NovaMarket...';

CREATE ROLE rol_admin;
CREATE ROLE rol_vendedor;
CREATE ROLE rol_almacenero;
CREATE ROLE rol_analista;
GO

/* ----------------------------------------------------------------------------
   SECCIÓN 4: ASIGNACIÓN GRANULAR DE PERMISOS (DCL: GRANT / DENY)
   ---------------------------------------------------------------------------- */
PRINT '>>> APLICANDO MATRIZ DE PERMISOS (PRINCIPIO DE MÍNIMO PRIVILEGIO)...';

-- 4.1 ROL ADMINISTRADOR (Control total sobre el esquema dbo)
GRANT CONTROL ON SCHEMA::dbo TO rol_admin;
GO

-- 4.2 ROL VENDEDOR (Opera clientes, pedidos y pagos; sin acceso a RRHH/Proveedores ni borrados)
GRANT SELECT                 ON dbo.Categoria     TO rol_vendedor;
GRANT SELECT                 ON dbo.Producto      TO rol_vendedor;
GRANT SELECT, INSERT, UPDATE ON dbo.Cliente       TO rol_vendedor;
GRANT SELECT, INSERT, UPDATE ON dbo.Pedido        TO rol_vendedor;
GRANT SELECT, INSERT, UPDATE ON dbo.DetallePedido TO rol_vendedor;
GRANT SELECT, INSERT, UPDATE ON dbo.Pago          TO rol_vendedor;

DENY DELETE ON dbo.Cliente       TO rol_vendedor;
DENY DELETE ON dbo.Pedido        TO rol_vendedor;
DENY DELETE ON dbo.DetallePedido TO rol_vendedor;
DENY DELETE ON dbo.Pago          TO rol_vendedor;
DENY SELECT ON dbo.Proveedor     TO rol_vendedor;
DENY SELECT ON dbo.Empleado      TO rol_vendedor;
GO

-- 4.3 ROL ALMACENERO (Gestiona stock y proveedores; no altera precios ni ve pagos/clientes)
GRANT SELECT, INSERT, UPDATE ON dbo.Categoria     TO rol_almacenero;
GRANT SELECT, INSERT, UPDATE ON dbo.Proveedor     TO rol_almacenero;
GRANT SELECT                 ON dbo.Pedido        TO rol_almacenero;
GRANT SELECT                 ON dbo.DetallePedido TO rol_almacenero;
GRANT SELECT, INSERT         ON dbo.Producto      TO rol_almacenero;
GRANT UPDATE (Stock, StockMinimo, Activo) ON dbo.Producto TO rol_almacenero;

DENY UPDATE (PrecioCosto, PrecioLista) ON dbo.Producto TO rol_almacenero;
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.Cliente  TO rol_almacenero;
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.Pago     TO rol_almacenero;
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.Empleado TO rol_almacenero;
GO

-- 4.4 ROL ANALISTA (Solo lectura global para reportes y BI; cero escritura)
GRANT SELECT ON SCHEMA::dbo TO rol_analista;
DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo TO rol_analista;
GO

/* ----------------------------------------------------------------------------
   SECCIÓN 5: CREACIÓN DE USUARIOS DE BD Y VINCULACIÓN A ROLES
   ---------------------------------------------------------------------------- */
PRINT '>>> CREANDO USUARIOS DE BASE DE DATOS Y ASIGNANDO ROLES...';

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

/* ----------------------------------------------------------------------------
   SECCIÓN 6: ADMINISTRACIÓN DE CLAVES Y CERTIFICADOS
   Cadena de protección: Master Key (DMK) -> Certificado -> Clave Simétrica.
   ---------------------------------------------------------------------------- */
PRINT '>>> CONFIGURANDO CLAVE MAESTRA, CERTIFICADO Y CLAVE SIMÉTRICA...';

CREATE MASTER KEY ENCRYPTION BY PASSWORD = N'MasterKeyNova2026$';
GO

CREATE CERTIFICATE cert_NovaMarket
    WITH SUBJECT = 'Certificado de proteccion de datos - PA4_NovaMarket',
         EXPIRY_DATE = '2030-12-31';
GO

CREATE SYMMETRIC KEY sk_NovaMarket
    WITH ALGORITHM = AES_256
    ENCRYPTION BY CERTIFICATE cert_NovaMarket;
GO

/* ----------------------------------------------------------------------------
   SECCIÓN 7: AUDITORÍA DE CONFIGURACIÓN (METADATOS DE ROLES, PERMISOS Y CLAVES)
   ---------------------------------------------------------------------------- */
-- 7.1 Relación Rol -> Usuario -> Login
SELECT 
    r.name      AS Rol_BaseDatos,
    u.name      AS Usuario_BD,
    l.name      AS Login_Servidor,
    l.type_desc AS Tipo_Autenticacion
FROM sys.database_role_members rm
JOIN sys.database_principals r ON rm.role_principal_id = r.principal_id
JOIN sys.database_principals u ON rm.member_principal_id = u.principal_id
JOIN sys.server_principals l   ON u.sid = l.sid
WHERE r.name LIKE 'rol_%'
ORDER BY r.name;

-- 7.2 Detalle granular de permisos GRANT / DENY asignados por rol
SELECT 
    dp.name AS Rol,
    p.state_desc AS Estado,
    p.permission_name AS Permiso,
    CASE p.class_desc
        WHEN 'SCHEMA'           THEN 'Esquema: ' + SCHEMA_NAME(p.major_id)
        WHEN 'OBJECT_OR_COLUMN' THEN OBJECT_NAME(p.major_id)
                                     + CASE WHEN p.minor_id > 0
                                            THEN '.' + COL_NAME(p.major_id, p.minor_id)
                                            ELSE '' END
        ELSE CAST(p.major_id AS VARCHAR(20))
    END AS Objeto_o_Columna
FROM sys.database_permissions p
JOIN sys.database_principals dp ON p.grantee_principal_id = dp.principal_id
WHERE dp.name LIKE 'rol_%'
ORDER BY dp.name, p.state_desc DESC, Objeto_o_Columna;

-- 7.3 Verificación de claves y certificados creados
SELECT name AS Objeto_Criptografico, 'Clave Simétrica' AS Tipo FROM sys.symmetric_keys
UNION ALL
SELECT name, 'Certificado Digital' FROM sys.certificates WHERE name = 'cert_NovaMarket';
GO

/* ----------------------------------------------------------------------------
   SECCIÓN 8: BATERÍA DE PRUEBAS DE ACCESO (ÉXITOS Y BLOQUEOS CONTROLADOS)
   Se combina EXECUTE AS USER + TRY/CATCH + BEGIN TRAN/ROLLBACK para probar
   operaciones reales sin alterar los datos permanentes de la base.
   ---------------------------------------------------------------------------- */

PRINT '-------------------------------------------------------------------';
PRINT 'PRUEBA 1: PERFIL VENDEDOR (usr_vendedor_martin)';
PRINT '-------------------------------------------------------------------';
EXECUTE AS USER = 'usr_vendedor_martin';

-- 1A. PERMITIDO: Consultar clientes y registrar un pago (con ROLLBACK para no ensuciar datos)
BEGIN TRAN;
BEGIN TRY
    INSERT INTO dbo.Pago (PedidoID, FechaPago, Monto, Metodo)
    VALUES (5, CAST(GETDATE() AS DATE), 50.00, 'Yape');
    PRINT '[OK - PERMITIDO] El vendedor registró un pago de prueba correctamente.';
END TRY
BEGIN CATCH
    PRINT '[ERROR INESPERADO] ' + ERROR_MESSAGE();
END CATCH;
ROLLBACK TRAN;

-- 1B. DENEGADO: Intentar leer datos de Empleados o eliminar un Pedido
BEGIN TRY
    EXEC('SELECT TOP 1 * FROM dbo.Empleado');
    PRINT '[ALERTA] El vendedor pudo leer Empleado.';
END TRY
BEGIN CATCH
    PRINT '[BLOQUEO EXITOSO - DENY] SELECT Empleado -> ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC('DELETE FROM dbo.Pedido WHERE PedidoID = 1');
    PRINT '[ALERTA] El vendedor pudo eliminar un Pedido.';
END TRY
BEGIN CATCH
    PRINT '[BLOQUEO EXITOSO - DENY] DELETE Pedido -> ' + ERROR_MESSAGE();
END CATCH;

REVERT;
GO

PRINT '-------------------------------------------------------------------';
PRINT 'PRUEBA 2: PERFIL ALMACENERO (usr_almacen_sofia)';
PRINT '-------------------------------------------------------------------';
EXECUTE AS USER = 'usr_almacen_sofia';

-- 2A. PERMITIDO: Actualizar el Stock de un producto (columna autorizada)
BEGIN TRAN;
BEGIN TRY
    UPDATE dbo.Producto SET Stock = 15 WHERE ProductoID = 2;
    PRINT '[OK - PERMITIDO] El almacenero actualizó el Stock del ProductoID = 2.';
END TRY
BEGIN CATCH
    PRINT '[ERROR INESPERADO] ' + ERROR_MESSAGE();
END CATCH;
ROLLBACK TRAN;

-- 2B. DENEGADO: Intentar alterar PrecioLista o consultar Pagos
BEGIN TRY
    EXEC('UPDATE dbo.Producto SET PrecioLista = 10.00 WHERE ProductoID = 2');
    PRINT '[ALERTA] El almacenero modificó precios.';
END TRY
BEGIN CATCH
    PRINT '[BLOQUEO EXITOSO - DENY] UPDATE PrecioLista -> ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC('SELECT TOP 1 * FROM dbo.Pago');
    PRINT '[ALERTA] El almacenero leyó Pagos.';
END TRY
BEGIN CATCH
    PRINT '[BLOQUEO EXITOSO - DENY] SELECT Pago -> ' + ERROR_MESSAGE();
END CATCH;

REVERT;
GO

PRINT '-------------------------------------------------------------------';
PRINT 'PRUEBA 3: PERFIL ANALISTA (usr_analista_andres)';
PRINT '-------------------------------------------------------------------';
EXECUTE AS USER = 'usr_analista_andres';

-- 3A. PERMITIDO: Consultar indicadores de ventas
BEGIN TRY
    DECLARE @TotalVentas DECIMAL(10,2);
    SELECT @TotalVentas = SUM(Monto) FROM dbo.Pago;
    PRINT '[OK - PERMITIDO] El analista consultó el total recaudado: S/ ' + CAST(@TotalVentas AS VARCHAR(20));
END TRY
BEGIN CATCH
    PRINT '[ERROR INESPERADO] ' + ERROR_MESSAGE();
END CATCH;

-- 3B. DENEGADO: Intentar modificar un pedido (escritura prohibida)
BEGIN TRY
    EXEC('UPDATE dbo.Pedido SET Estado = ''ANULADO'' WHERE PedidoID = 5');
    PRINT '[ALERTA] El analista modificó un pedido.';
END TRY
BEGIN CATCH
    PRINT '[BLOQUEO EXITOSO - DENY] UPDATE Pedido -> ' + ERROR_MESSAGE();
END CATCH;

REVERT;
GO

PRINT '-------------------------------------------------------------------';
PRINT 'PRUEBA 4: PERFIL ADMINISTRADOR (usr_admin_rosa)';
PRINT '-------------------------------------------------------------------';
EXECUTE AS USER = 'usr_admin_rosa';

-- 4A. PERMITIDO: Control total sobre tablas sensibles y operativas
BEGIN TRY
    DECLARE @TotalEmpleados INT;
    SELECT @TotalEmpleados = COUNT(*) FROM dbo.Empleado;
    PRINT '[OK - PERMITIDO] El administrador accedió sin restricciones a Empleado (Registros: ' + CAST(@TotalEmpleados AS VARCHAR(10)) + ').';
END TRY
BEGIN CATCH
    PRINT '[ERROR INESPERADO] ' + ERROR_MESSAGE();
END CATCH;

REVERT;
GO

/* ----------------------------------------------------------------
                       JUSTIFICACIÓN
   ----------------------------------------------------------------
   Escogimos el modo mixto entre Windows y SQL Server para dividir la
   administración local del servidor de los accesos de la empresa.
   Esto permite gestionar cuentas independientes del sistema operativo para
   terminales compartidas o aplicaciones. Debido a que asignar permisos
   individuales dificulta el mantenimiento y eleva el riesgo de errores, se
   crearon 4 roles alineados a los cargos reales de dbo.Empleado (rol_admin,
   rol_vendedor, rol_almacenero y rol_analista), aplicando sentencias DCL
   (GRANT y DENY a nivel de tabla y columna) para que cada trabajador acceda
   únicamente a lo necesario y evitar borrados accidentales, alteración de
   precios o fuga de datos confidenciales.

   Asimismo, las pruebas se estructuraron combinando EXECUTE AS USER con
   bloques TRY/CATCH y transacciones reversibles (ROLLBACK) para demostrar de
   forma controlada tanto las operaciones permitidas como los bloqueos del
   motor sin dejar registros residuales en la base. Finalmente, mientras los
   logins y roles controlan quién ingresa y qué acciones puede ejecutar, la
   Clave Maestra de Base de Datos (DMK), el certificado (cert_NovaMarket) y la
   clave simétrica (sk_NovaMarket) completan la seguridad protegiendo la
   confidencialidad de los datos en reposo (cifrado de columnas, archivos
   .mdf/.ldf y copias de seguridad) y en tránsito, además de permitir la firma
   segura de módulos T-SQL.
   ---------------------------------------------------------------------------- */



  
