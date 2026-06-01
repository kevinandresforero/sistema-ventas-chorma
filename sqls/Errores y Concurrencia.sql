-- ============================================================
-- PLATAFORMA E-COMMERCE
-- Script 04: Simulación de Errores y Concurrencia
-- ============================================================
-- Para los casos con dos sesiones:
--   Abrir DOS ventanas de psql o dos pestañas en pgAdmin.
--   Ejecutar cada bloque en el orden [SESIÓN A] / [SESIÓN B].
-- ============================================================

SET search_path = ecommerce;

-- ============================================================
-- CASO 1: DOBLE COMPRA DEL ÚLTIMO STOCK (Lost Update)
-- ============================================================
-- ESCENARIO:
--   Solo queda 1 audífono Sony (producto_id=2, stock=1 tras datos prueba).
--   Ana y Carlos intentan comprarlo exactamente al mismo tiempo.
--
-- SIN CONTROL: ambas sesiones leen stock=1, ambas insertan,
--   el UPDATE final deja stock=-1 → rompe el CHECK constraint
--   o peor: lo procesa si no hubiera CHECK.
--
-- CON CONTROL (SELECT FOR UPDATE): la segunda sesión se bloquea
--   hasta que la primera confirme. Luego ve stock=0 y falla limpio.

-- --- SIN CONTROL (reproducir el problema) ---
-- Ejecutar ambas sesiones sin FOR UPDATE para ver el fallo:

-- [SESIÓN A]
BEGIN;
SELECT stock FROM productos WHERE producto_id = 2;   -- ve 1
-- (pausa, esperar que B también lea)

-- [SESIÓN B]
BEGIN;
SELECT stock FROM productos WHERE producto_id = 2;   -- también ve 1
-- Ambas creen que hay stock. El problema ya ocurrió.

-- [SESIÓN A] completa
INSERT INTO detalle_pedido (pedido_id, producto_id, cantidad, precio_unit)
VALUES (1, 2, 1, 899000);   -- solo como demo
UPDATE productos SET stock = stock - 1 WHERE producto_id = 2;
COMMIT;  -- stock queda en 0

-- [SESIÓN B] completa sin saberlo (stock ya es 0, pero B no lo sabe)
INSERT INTO detalle_pedido (pedido_id, producto_id, cantidad, precio_unit)
VALUES (2, 2, 1, 899000);
UPDATE productos SET stock = stock - 1 WHERE producto_id = 2;
COMMIT;  -- stock queda en -1 → si no hay CHECK, corrupto

ROLLBACK;  -- limpiar

-- --- CON CONTROL (usar la función crear_pedido) ---
-- La función hace SELECT FOR UPDATE, así que B queda bloqueada
-- hasta que A haga COMMIT, y entonces B ve stock=0 y retorna error.

-- [SESIÓN A]
SELECT * FROM crear_pedido(
    1, 1, 'TARJETA',
    ARRAY[ ROW(2, 1)::carrito_item ]
);
-- Éxito: pedido creado, stock = 0

-- [SESIÓN B] (ejecutar mientras A está en progreso)
SELECT * FROM crear_pedido(
    2, 3, 'PSE',
    ARRAY[ ROW(2, 1)::carrito_item ]
);
-- Resultado: ERROR: stock insuficiente para "Audífonos Sony WH-1000XM5"

-- ============================================================
-- CASO 2: DIRTY READ
-- ============================================================
-- ESCENARIO:
--   Sesión A actualiza el precio de un producto pero NO confirma.
--   Sesión B intenta leer ese precio.
--
-- En READ UNCOMMITTED: B vería el precio nuevo (no confirmado)
--   → si A hace ROLLBACK, B usó un precio que nunca existió.
--
-- PostgreSQL previene esto: aunque pidas READ UNCOMMITTED,
--   lo trata como READ COMMITTED. B siempre ve el último COMMIT.

-- [SESIÓN A]
BEGIN;
UPDATE productos SET precio = 1 WHERE producto_id = 1;
-- NO hacer COMMIT todavía → precio "sucio" en memoria

-- [SESIÓN B]
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
BEGIN;
SELECT precio FROM productos WHERE producto_id = 1;
-- Resultado: ve el precio ORIGINAL (no el 1 de A)
-- PostgreSQL eleva automáticamente a READ COMMITTED
-- → Dirty Read IMPOSIBLE en PostgreSQL
COMMIT;

-- [SESIÓN A]
ROLLBACK;   -- el precio nunca cambió oficialmente

-- ============================================================
-- CASO 3: DEADLOCK entre pedidos concurrentes
-- ============================================================
-- ESCENARIO:
--   A quiere comprar laptop (prod 3) y cargador (prod 4).
--   B quiere comprar cargador (prod 4) y laptop (prod 3).
--   Cada uno bloquea primero su primer producto.
--   Al intentar bloquear el segundo → DEADLOCK.
--
-- SOLUCIÓN: en crear_pedido() siempre ordenar los productos
--   por producto_id ASC antes de bloquear. Si A y B bloquean
--   en el mismo orden, uno espera al otro sin ciclo.

-- [SESIÓN A] — bloquea prod 3
BEGIN;
UPDATE productos SET stock = stock WHERE producto_id = 3;

-- [SESIÓN B] — bloquea prod 4
BEGIN;
UPDATE productos SET stock = stock WHERE producto_id = 4;

-- [SESIÓN A] — intenta bloquear prod 4 → espera a B
UPDATE productos SET stock = stock WHERE producto_id = 4;

-- [SESIÓN B] — intenta bloquear prod 3 → DEADLOCK
UPDATE productos SET stock = stock WHERE producto_id = 3;
-- PostgreSQL lanza:
-- ERROR: deadlock detected
-- DETAIL: Process X waits for ShareLock on transaction Y...
-- Una sesión se cancela, la otra continúa.

-- Limpiar
ROLLBACK;   -- en ambas sesiones

-- ============================================================
-- CASO 4: VIOLACIÓN DE RESTRICCIÓN (fallo a mitad de transacción)
-- ============================================================
-- Muestra que el CHECK (stock >= 0) actúa como segunda defensa.
-- Si nuestra lógica fallara, la BD igual rechaza dejar stock negativo.

BEGIN;
    -- Intentar descontar más stock del disponible
    UPDATE productos
    SET stock = stock - 9999
    WHERE producto_id = 1;
    -- ERROR: new row for relation "productos" violates
    -- check constraint "productos_stock_check"
    -- La transacción queda en estado de error → solo se puede hacer ROLLBACK
ROLLBACK;

-- Verificar que el stock NO cambió
SELECT producto_id, nombre, stock FROM productos WHERE producto_id = 1;

-- ============================================================
-- Consulta: ver nivel de aislamiento actual y locks activos
-- ============================================================
SHOW default_transaction_isolation;

-- Ver bloqueos activos (útil durante las demos en la sustentación)
SELECT
    pid,
    wait_event_type,
    wait_event,
    state,
    query
FROM pg_stat_activity
WHERE wait_event_type = 'Lock'
  AND datname = current_database();
