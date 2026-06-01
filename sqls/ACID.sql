-- ============================================================
-- PLATAFORMA E-COMMERCE
-- Script 03: Transacción ACID — Crear Pedido (Checkout)
-- ============================================================
--
-- DESCRIPCIÓN:
--   "Realizar una compra" es la operación crítica del negocio.
--   Un carrito (lista de productos + cantidades) se convierte
--   en un pedido real. Involucra:
--     1. Validar que cada producto tiene stock suficiente
--     2. Crear la cabecera del pedido
--     3. Insertar cada línea de detalle
--     4. Decrementar el stock de cada producto
--     5. Crear el registro de pago
--
-- PROPIEDADES ACID:
--   A (Atomicidad):   Todo ocurre o nada. Si el stock del
--                     producto 3 falla, los productos 1 y 2
--                     también se revierten.
--   C (Consistencia): stock nunca queda negativo. CHECK constraint
--                     y validación en la función lo garantizan.
--   I (Aislamiento):  SELECT FOR UPDATE bloquea cada producto
--                     antes de decrementar. Dos usuarios comprando
--                     el último item no pueden ambos tener éxito.
--   D (Durabilidad):  Tras COMMIT, el pedido persiste aunque
--                     el servidor se reinicie inmediatamente.
-- ============================================================

SET search_path = ecommerce;

-- ============================================================
-- TIPO: carrito_item  (para pasar el carrito a la función)
-- ============================================================
CREATE TYPE carrito_item AS (
    producto_id INT,
    cantidad    INT
);

-- ============================================================
-- FUNCIÓN PRINCIPAL: crear_pedido
-- Recibe el carrito completo y ejecuta todo en una transacción
-- ============================================================
CREATE OR REPLACE FUNCTION crear_pedido(
    p_usuario_id  INT,
    p_direccion_id INT,
    p_metodo_pago VARCHAR(30),
    p_carrito     carrito_item[]   -- array de (producto_id, cantidad)
)
RETURNS TABLE (
    ok         BOOLEAN,
    pedido_id  INT,
    mensaje    TEXT
)
LANGUAGE plpgsql AS $$
DECLARE
    v_item        carrito_item;
    v_stock       INT;
    v_precio      NUMERIC(12,2);
    v_activo      BOOLEAN;
    v_nombre_prod VARCHAR(200);
    v_total       NUMERIC(12,2) := 0;
    v_pedido_id   INT;
BEGIN
    -- ----------------------------------------------------------
    -- PASO 1: Validar usuario activo
    -- ----------------------------------------------------------
    IF NOT EXISTS (
        SELECT 1 FROM usuarios
        WHERE usuario_id = p_usuario_id AND activo = TRUE
    ) THEN
        RETURN QUERY SELECT FALSE, NULL::INT, 'ERROR: usuario no encontrado o inactivo';
        RETURN;
    END IF;

    -- Validar que la dirección pertenece al usuario
    IF NOT EXISTS (
        SELECT 1 FROM direcciones
        WHERE direccion_id = p_direccion_id
          AND usuario_id   = p_usuario_id
    ) THEN
        RETURN QUERY SELECT FALSE, NULL::INT,
            'ERROR: dirección no válida para este usuario';
        RETURN;
    END IF;

    -- Validar carrito no vacío
    IF array_length(p_carrito, 1) IS NULL THEN
        RETURN QUERY SELECT FALSE, NULL::INT, 'ERROR: el carrito está vacío';
        RETURN;
    END IF;

    -- ----------------------------------------------------------
    -- PASO 2: Bloquear y validar stock de TODOS los productos
    -- (SELECT FOR UPDATE — AISLAMIENTO)
    -- Se hace ANTES de insertar para fallar temprano y barato.
    -- ----------------------------------------------------------
    FOREACH v_item IN ARRAY p_carrito LOOP

        SELECT p.stock, p.precio, p.activo, p.nombre
        INTO   v_stock,  v_precio,  v_activo,  v_nombre_prod
        FROM   productos p
        WHERE  p.producto_id = v_item.producto_id
        FOR UPDATE;  -- bloquea la fila hasta COMMIT/ROLLBACK

        IF NOT FOUND THEN
            RETURN QUERY SELECT FALSE, NULL::INT,
                FORMAT('ERROR: producto_id %s no existe', v_item.producto_id);
            RETURN;
        END IF;

        IF NOT v_activo THEN
            RETURN QUERY SELECT FALSE, NULL::INT,
                FORMAT('ERROR: "%s" no está disponible', v_nombre_prod);
            RETURN;
        END IF;

        IF v_stock < v_item.cantidad THEN
            RETURN QUERY SELECT FALSE, NULL::INT,
                FORMAT('ERROR: stock insuficiente para "%s" (disponible: %s, solicitado: %s)',
                       v_nombre_prod, v_stock, v_item.cantidad);
            RETURN;
        END IF;

        v_total := v_total + (v_precio * v_item.cantidad);
    END LOOP;

    -- ----------------------------------------------------------
    -- PASO 3: Crear cabecera del pedido
    -- ----------------------------------------------------------
    INSERT INTO pedidos (usuario_id, direccion_id, estado, total)
    VALUES (p_usuario_id, p_direccion_id, 'PENDIENTE', v_total)
    RETURNING pedidos.pedido_id INTO v_pedido_id;

    -- ----------------------------------------------------------
    -- PASO 4: Insertar detalle y descontar stock
    -- (ATOMICIDAD: ambas operaciones van juntas por producto)
    -- ----------------------------------------------------------
    FOREACH v_item IN ARRAY p_carrito LOOP

        SELECT precio INTO v_precio
        FROM productos WHERE producto_id = v_item.producto_id;

        INSERT INTO detalle_pedido (pedido_id, producto_id, cantidad, precio_unit)
        VALUES (v_pedido_id, v_item.producto_id, v_item.cantidad, v_precio);

        -- CONSISTENCIA: el CHECK (stock >= 0) detendría esto
        -- si nuestra lógica fallara, como segunda línea de defensa
        UPDATE productos
        SET stock = stock - v_item.cantidad
        WHERE producto_id = v_item.producto_id;

    END LOOP;

    -- ----------------------------------------------------------
    -- PASO 5: Registrar el pago en estado PENDIENTE
    -- ----------------------------------------------------------
    INSERT INTO pagos (pedido_id, metodo, estado, monto)
    VALUES (v_pedido_id, p_metodo_pago, 'PENDIENTE', v_total);

    -- DURABILIDAD: el COMMIT del llamador (o el auto-commit)
    -- garantiza que todo queda en disco.
    RETURN QUERY SELECT TRUE, v_pedido_id,
        FORMAT('OK: pedido #%s creado. Total: $%s COP. Pendiente de pago.',
               v_pedido_id, v_total);

EXCEPTION
    WHEN OTHERS THEN
        -- Captura cualquier error inesperado y hace ROLLBACK implícito
        RETURN QUERY SELECT FALSE, NULL::INT,
            FORMAT('ERROR inesperado: %s', SQLERRM);
END;
$$;

-- ============================================================
-- FUNCIÓN: cancelar_pedido
-- Solo se puede cancelar si está en estado PENDIENTE o PAGADO
-- Devuelve el stock y marca el pago como REEMBOLSADO
-- ============================================================
CREATE OR REPLACE FUNCTION cancelar_pedido(
    p_pedido_id  INT,
    p_usuario_id INT
)
RETURNS TABLE (ok BOOLEAN, mensaje TEXT)
LANGUAGE plpgsql AS $$
DECLARE
    v_estado     VARCHAR(20);
    v_owner      INT;
BEGIN
    -- Bloquear el pedido
    SELECT estado, usuario_id
    INTO   v_estado, v_owner
    FROM   pedidos
    WHERE  pedido_id = p_pedido_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, 'ERROR: pedido no encontrado';
        RETURN;
    END IF;

    IF v_owner <> p_usuario_id THEN
        RETURN QUERY SELECT FALSE, 'ERROR: el pedido no pertenece a este usuario';
        RETURN;
    END IF;

    IF v_estado NOT IN ('PENDIENTE', 'PAGADO') THEN
        RETURN QUERY SELECT FALSE,
            FORMAT('ERROR: no se puede cancelar un pedido en estado %s', v_estado);
        RETURN;
    END IF;

    -- Devolver stock de cada producto
    UPDATE productos p
    SET stock = stock + dp.cantidad
    FROM detalle_pedido dp
    WHERE dp.pedido_id   = p_pedido_id
      AND dp.producto_id = p.producto_id;

    -- Actualizar estado del pedido
    UPDATE pedidos
    SET estado = 'CANCELADO', actualizado_en = NOW()
    WHERE pedido_id = p_pedido_id;

    -- Marcar pago como reembolsado si estaba aprobado
    UPDATE pagos
    SET estado = CASE WHEN estado = 'APROBADO' THEN 'REEMBOLSADO' ELSE 'RECHAZADO' END
    WHERE pedido_id = p_pedido_id;

    RETURN QUERY SELECT TRUE,
        FORMAT('OK: pedido #%s cancelado. Stock restaurado.', p_pedido_id);
END;
$$;

-- ============================================================
-- FUNCIÓN: confirmar_pago
-- Simula la respuesta de una pasarela de pagos
-- ============================================================
CREATE OR REPLACE FUNCTION confirmar_pago(
    p_pedido_id  INT,
    p_referencia VARCHAR(100)
)
RETURNS TABLE (ok BOOLEAN, mensaje TEXT)
LANGUAGE plpgsql AS $$
DECLARE
    v_estado_pago VARCHAR(20);
BEGIN
    SELECT estado INTO v_estado_pago
    FROM pagos WHERE pedido_id = p_pedido_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, 'ERROR: pago no encontrado';
        RETURN;
    END IF;

    IF v_estado_pago <> 'PENDIENTE' THEN
        RETURN QUERY SELECT FALSE,
            FORMAT('ERROR: el pago ya está en estado %s', v_estado_pago);
        RETURN;
    END IF;

    UPDATE pagos
    SET estado = 'APROBADO', referencia = p_referencia, pagado_en = NOW()
    WHERE pedido_id = p_pedido_id;

    UPDATE pedidos
    SET estado = 'PAGADO', actualizado_en = NOW()
    WHERE pedido_id = p_pedido_id;

    RETURN QUERY SELECT TRUE,
        FORMAT('OK: pago #%s aprobado. Pedido actualizado a PAGADO.', p_pedido_id);
END;
$$;

-- ============================================================
-- DEMOS
-- ============================================================
SET search_path = ecommerce;

-- CASO EXITOSO: María compra una camiseta y un libro
SELECT * FROM crear_pedido(
    5,    -- usuario_id: María
    6,    -- direccion_id: su dirección
    'NEQUI',
    ARRAY[
        ROW(5,  2)::carrito_item,   -- 2 camisetas
        ROW(13, 1)::carrito_item    -- 1 Clean Code
    ]
);

-- Confirmar el pago del pedido recién creado (asumiendo que quedó como pedido_id=5)
-- SELECT * FROM confirmar_pago(5, 'NQ-2024-999');

-- CASO FALLIDO A: producto agotado (chaqueta, producto_id=7, stock=0)
SELECT * FROM crear_pedido(
    1, 1, 'TARJETA',
    ARRAY[ ROW(7, 1)::carrito_item ]
);

-- CASO FALLIDO B: pedir más unidades de las disponibles
SELECT * FROM crear_pedido(
    2, 3, 'PSE',
    ARRAY[ ROW(3, 99)::carrito_item ]  -- 99 laptops, solo hay 4
);

-- CASO FALLIDO C: usuario inexistente
SELECT * FROM crear_pedido(
    999, 1, 'TARJETA',
    ARRAY[ ROW(1, 1)::carrito_item ]
);

-- TRANSACCIÓN EXPLÍCITA (para demostrar rollback en la sustentación)
BEGIN;
    -- Bloquea producto
    SELECT producto_id, nombre, stock FROM productos WHERE producto_id = 1 FOR UPDATE;
    -- Inserta pedido
    INSERT INTO pedidos (usuario_id, direccion_id, estado, total)
    VALUES (1, 1, 'PENDIENTE', 1299000);
    -- Simula fallo → descomentar para demostrar rollback
    -- ROLLBACK;
    -- O completar con éxito:
    UPDATE productos SET stock = stock - 1 WHERE producto_id = 1;
COMMIT;
