-- ============================================================
-- PLATAFORMA E-COMMERCE
--  Datos de prueba
-- ============================================================
SET search_path = ecommerce;

-- ------------------------------------------------------------
-- CATEGORÍAS
-- ------------------------------------------------------------
INSERT INTO categorias (nombre, descripcion) VALUES
('Electrónica',   'Celulares, computadores y accesorios tecnológicos'),
('Ropa',          'Prendas de vestir para hombre y mujer'),
('Hogar',         'Muebles, decoración y electrodomésticos'),
('Deportes',      'Equipos y ropa deportiva'),
('Libros',        'Libros físicos y material educativo');

-- ------------------------------------------------------------
-- PRODUCTOS (variedad de stocks, incluyendo uno agotado)
-- ------------------------------------------------------------
INSERT INTO productos (categoria_id, nombre, descripcion, precio, stock) VALUES
-- Electrónica
(1, 'Smartphone Samsung Galaxy A54',
    'Pantalla AMOLED 6.4", 128GB, cámara 50MP, batería 5000mAh',
    1299000, 15),
(1, 'Audífonos Sony WH-1000XM5',
    'Cancelación de ruido activa, 30h batería, Bluetooth 5.2',
    899000, 8),
(1, 'Laptop Lenovo IdeaPad 3',
    'Procesador Ryzen 5, 8GB RAM, 512GB SSD, pantalla 15.6"',
    2450000, 5),
(1, 'Cargador USB-C 65W',
    'Compatible con laptops y smartphones, carga rápida',
    89000, 30),
-- Ropa
(2, 'Camiseta básica algodón',
    'Camiseta unisex 100% algodón, disponible en varios colores',
    45000, 50),
(2, 'Jean slim fit azul oscuro',
    'Jean de corte slim, tela strech, tallas 28-38',
    189000, 20),
(2, 'Chaqueta impermeable Outdoor',
    'Chaqueta cortaviento, ideal para lluvia, tallas S-XL',
    320000, 0),  -- AGOTADO: para probar ese caso
-- Hogar
(3, 'Silla ergonómica de oficina',
    'Soporte lumbar ajustable, apoyabrazos 3D, base giratoria',
    750000, 7),
(3, 'Lámpara LED de escritorio',
    'Luz ajustable 3 temperaturas, puerto USB, brazo flexible',
    120000, 18),
-- Deportes
(4, 'Tenis running Nike Air Zoom',
    'Suela amortiguada, transpirable, tallas 37-45',
    520000, 12),
(4, 'Colchoneta de yoga antideslizante',
    'Grosor 6mm, material TPE, 183x61cm',
    95000, 25),
-- Libros
(5, 'Fundamentos de Bases de Datos - Silberschatz',
    'Séptima edición, referencia para sistemas de BD relacionales',
    185000, 10),
(5, 'Clean Code - Robert Martin',
    'Guía de buenas prácticas en desarrollo de software',
    160000, 6);

-- ------------------------------------------------------------
-- USUARIOS
-- ------------------------------------------------------------
INSERT INTO usuarios (email, nombre, apellido, telefono) VALUES
('ana.garcia@gmail.com',    'Ana',     'García',    '3001234567'),
('carlos.mora@hotmail.com', 'Carlos',  'Mora',      '3109876543'),
('luisa.perez@gmail.com',   'Luisa',   'Pérez',     '3201112233'),
('pedro.suarez@outlook.com','Pedro',   'Suárez',    '3154445566'),
('maria.gomez@gmail.com',   'María',   'Gómez',     NULL);

-- ------------------------------------------------------------
-- DIRECCIONES (algunos usuarios tienen varias)
-- ------------------------------------------------------------
INSERT INTO direcciones (usuario_id, alias, calle, ciudad, departamento, codigo_postal, es_principal) VALUES
(1, 'Casa',    'Cra 15 #80-20 Apto 301', 'Bogotá',      'Cundinamarca', '110231', TRUE),
(1, 'Trabajo', 'Cl 72 #10-07 Piso 4',   'Bogotá',      'Cundinamarca', '110221', FALSE),
(2, 'Casa',    'Av El Poblado #1-50',     'Medellín',    'Antioquia',    '050021', TRUE),
(3, 'Casa',    'Cra 5 #12-30',            'Cali',        'Valle',        '760001', TRUE),
(4, 'Casa',    'Cl 30 #25-10',            'Barranquilla','Atlántico',    '080001', TRUE),
(5, 'Casa',    'Cra 8 #15-20',            'Bogotá',      'Cundinamarca', '110111', TRUE);

-- ------------------------------------------------------------
-- PEDIDOS DE EJEMPLO
-- ------------------------------------------------------------
-- Pedido 1: Ana compra smartphone + audífonos (PAGADO)
INSERT INTO pedidos (usuario_id, direccion_id, estado, total)
VALUES (1, 1, 'PAGADO', 2198000);

INSERT INTO detalle_pedido (pedido_id, producto_id, cantidad, precio_unit) VALUES
(1, 1, 1, 1299000),
(1, 2, 1,  899000);

-- Descuento de stock
UPDATE productos SET stock = stock - 1 WHERE producto_id IN (1, 2);

-- Pago del pedido 1
INSERT INTO pagos (pedido_id, metodo, estado, monto, referencia, pagado_en)
VALUES (1, 'TARJETA', 'APROBADO', 2198000, 'TXN-2024-001', NOW() - INTERVAL '2 days');

-- Pedido 2: Carlos compra laptop + cargador (ENVIADO)
INSERT INTO pedidos (usuario_id, direccion_id, estado, total)
VALUES (2, 3, 'ENVIADO', 2539000);

INSERT INTO detalle_pedido (pedido_id, producto_id, cantidad, precio_unit) VALUES
(2, 3, 1, 2450000),
(2, 4, 1,   89000);

UPDATE productos SET stock = stock - 1 WHERE producto_id IN (3, 4);

INSERT INTO pagos (pedido_id, metodo, estado, monto, referencia, pagado_en)
VALUES (2, 'PSE', 'APROBADO', 2539000, 'PSE-2024-002', NOW() - INTERVAL '5 days');

-- Pedido 3: Luisa compra libros (PENDIENTE, sin pago aún)
INSERT INTO pedidos (usuario_id, direccion_id, estado, total)
VALUES (3, 4, 'PENDIENTE', 345000);

INSERT INTO detalle_pedido (pedido_id, producto_id, cantidad, precio_unit) VALUES
(3, 12, 1, 185000),
(3, 13, 1, 160000);

UPDATE productos SET stock = stock - 1 WHERE producto_id IN (12, 13);

INSERT INTO pagos (pedido_id, metodo, estado, monto)
VALUES (3, 'NEQUI', 'PENDIENTE', 345000);

-- Pedido 4: Pedro compra tenis + colchoneta (CANCELADO — para demo)
INSERT INTO pedidos (usuario_id, direccion_id, estado, total)
VALUES (4, 5, 'CANCELADO', 615000);

INSERT INTO detalle_pedido (pedido_id, producto_id, cantidad, precio_unit) VALUES
(4, 10, 1, 520000),
(4, 11, 1,  95000);

-- Stock NO se descuenta porque está cancelado

INSERT INTO pagos (pedido_id, metodo, estado, monto)
VALUES (4, 'TARJETA', 'RECHAZADO', 615000);
