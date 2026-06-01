-- ============================================================
-- PLATAFORMA E-COMMERCE
-- Script 05: Consultas reales del sistema
-- (las que llama el frontend Streamlit)
-- ============================================================
SET search_path = ecommerce;

-- ============================================================
-- CATÁLOGO / TIENDA
-- ============================================================

-- Q1: Todos los productos disponibles (pantalla principal)
SELECT * FROM v_catalogo
WHERE disponibilidad = 'DISPONIBLE'
ORDER BY categoria, nombre;

-- Q2: Productos por categoría
SELECT * FROM v_catalogo
WHERE categoria = 'Electrónica'
ORDER BY precio ASC;

-- Q3: Buscar producto por nombre (búsqueda simple SQL)
--
SELECT * FROM v_catalogo
WHERE nombre ILIKE '%samsung%'
   OR descripcion ILIKE '%samsung%';

-- Q4: Detalle de un producto específico
SELECT
    p.producto_id,
    c.nombre AS categoria,
    p.nombre,
    p.descripcion,
    p.precio,
    p.stock,
    CASE WHEN p.stock > 5  THEN 'DISPONIBLE'
         WHEN p.stock > 0  THEN 'ÚLTIMAS UNIDADES'
         ELSE 'AGOTADO' END AS disponibilidad
FROM productos p
JOIN categorias c ON c.categoria_id = p.categoria_id
WHERE p.producto_id = 1;

-- ============================================================
-- USUARIO / CUENTA
-- ============================================================

-- Q5: Perfil del usuario con sus direcciones
SELECT
    u.usuario_id,
    u.email,
    u.nombre || ' ' || u.apellido AS nombre_completo,
    u.telefono,
    u.creado_en,
    json_agg(json_build_object(
        'alias',    d.alias,
        'calle',    d.calle,
        'ciudad',   d.ciudad,
        'principal',d.es_principal
    )) AS direcciones
FROM usuarios u
LEFT JOIN direcciones d ON d.usuario_id = u.usuario_id
WHERE u.usuario_id = 1
GROUP BY u.usuario_id, u.email, u.nombre, u.apellido,
         u.telefono, u.creado_en;

-- Q6: Historial de pedidos de un usuario
SELECT
    r.pedido_id,
    r.estado,
    r.total,
    r.creado_en,
    r.estado_pago,
    r.metodo,
    -- Cuántos productos tiene el pedido
    (SELECT COUNT(*) FROM detalle_pedido dp WHERE dp.pedido_id = r.pedido_id) AS items
FROM v_pedidos_resumen r
WHERE r.email = 'ana.garcia@gmail.com'
ORDER BY r.creado_en DESC;

-- Q7: Detalle completo de un pedido específico
SELECT
    p.pedido_id,
    p.estado,
    p.total,
    p.creado_en,
    d.calle || ', ' || d.ciudad AS direccion_envio,
    pg.metodo,
    pg.estado AS estado_pago,
    json_agg(json_build_object(
        'producto',   dp.producto,
        'cantidad',   dp.cantidad,
        'precio_unit',dp.precio_unit,
        'subtotal',   dp.subtotal
    )) AS items
FROM pedidos p
JOIN direcciones   d  ON d.direccion_id = p.direccion_id
LEFT JOIN pagos    pg ON pg.pedido_id   = p.pedido_id
JOIN v_detalle_pedido dp ON dp.pedido_id = p.pedido_id
WHERE p.pedido_id = 1
GROUP BY p.pedido_id, p.estado, p.total, p.creado_en,
         d.calle, d.ciudad, pg.metodo, pg.estado;

-- ============================================================
-- DASHBOARD / REPORTES (panel administrativo)
-- ============================================================

-- Q8: Estadísticas generales
SELECT
    (SELECT COUNT(*)        FROM productos WHERE activo = TRUE)     AS total_productos,
    (SELECT COUNT(*)        FROM usuarios  WHERE activo = TRUE)     AS total_usuarios,
    (SELECT COUNT(*)        FROM pedidos   WHERE estado = 'PENDIENTE') AS pedidos_pendientes,
    (SELECT COUNT(*)        FROM pedidos   WHERE estado = 'PAGADO')    AS pedidos_pagados,
    (SELECT COALESCE(SUM(monto),0) FROM pagos WHERE estado = 'APROBADO') AS ingresos_totales,
    (SELECT COUNT(*)        FROM productos WHERE stock = 0 AND activo = TRUE) AS productos_agotados;

-- Q9: Ventas por categoría
SELECT
    c.nombre AS categoria,
    SUM(dp.cantidad)  AS unidades_vendidas,
    SUM(dp.subtotal)  AS ingresos
FROM detalle_pedido dp
JOIN productos   p ON p.producto_id   = dp.producto_id
JOIN categorias  c ON c.categoria_id  = p.categoria_id
JOIN pedidos     pe ON pe.pedido_id   = dp.pedido_id
WHERE pe.estado NOT IN ('CANCELADO')
GROUP BY c.nombre
ORDER BY ingresos DESC;

-- Q10: Productos más vendidos
SELECT
    p.nombre,
    SUM(dp.cantidad) AS unidades_vendidas,
    SUM(dp.subtotal) AS ingresos_generados
FROM detalle_pedido dp
JOIN productos p  ON p.producto_id = dp.producto_id
JOIN pedidos   pe ON pe.pedido_id  = dp.pedido_id
WHERE pe.estado NOT IN ('CANCELADO')
GROUP BY p.producto_id, p.nombre
ORDER BY unidades_vendidas DESC
LIMIT 5;

-- Q11: Verificar uso de índices (para sustentación de optimización)
EXPLAIN ANALYZE
SELECT * FROM pedidos
WHERE usuario_id = 1
  AND estado = 'PAGADO';

EXPLAIN ANALYZE
SELECT * FROM productos
WHERE stock > 0
  AND activo = TRUE;
