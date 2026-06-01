-- PLATAFORMA E-COMMERCE
-- Esquema de la base de datos
-- Motor: PostgreSQL 14+
-- ============================================================

DROP SCHEMA IF EXISTS ecommerce CASCADE;
CREATE SCHEMA ecommerce;
SET search_path = ecommerce;

-- ============================================================
-- TABLA 1: categorias
-- Clasificación de productos (Electrónica, Ropa, Hogar, etc.)
-- ============================================================
CREATE TABLE categorias (
    categoria_id  SERIAL PRIMARY KEY,
    nombre        VARCHAR(100) NOT NULL UNIQUE,
    descripcion   TEXT,
    activa        BOOLEAN NOT NULL DEFAULT TRUE
);

-- ============================================================
-- TABLA 2: productos
-- Catálogo completo con precio e inventario
-- ============================================================
CREATE TABLE productos (
    producto_id   SERIAL PRIMARY KEY,
    categoria_id  INT NOT NULL,
    nombre        VARCHAR(200) NOT NULL,
    descripcion   TEXT,
    precio        NUMERIC(12,2) NOT NULL CHECK (precio > 0),
    stock         INT NOT NULL DEFAULT 0 CHECK (stock >= 0),
    activo        BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en     TIMESTAMP NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_prod_cat FOREIGN KEY (categoria_id)
        REFERENCES categorias(categoria_id)
);

-- ============================================================
-- TABLA 3: usuarios
-- Compradores registrados en la plataforma
-- ============================================================
CREATE TABLE usuarios (
    usuario_id    SERIAL PRIMARY KEY,
    email         VARCHAR(200) NOT NULL UNIQUE,
    nombre        VARCHAR(150) NOT NULL,
    apellido      VARCHAR(150) NOT NULL,
    telefono      VARCHAR(20),
    activo        BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en     TIMESTAMP NOT NULL DEFAULT NOW()
);

-- ============================================================
-- TABLA 4: direcciones
-- Direcciones de envío asociadas a un usuario
-- ============================================================
CREATE TABLE direcciones (
    direccion_id  SERIAL PRIMARY KEY,
    usuario_id    INT NOT NULL,
    alias         VARCHAR(50) NOT NULL DEFAULT 'Casa',
    calle         VARCHAR(250) NOT NULL,
    ciudad        VARCHAR(100) NOT NULL,
    departamento  VARCHAR(100),
    codigo_postal VARCHAR(20),
    es_principal  BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT fk_dir_usuario FOREIGN KEY (usuario_id)
        REFERENCES usuarios(usuario_id)
);

-- ============================================================
-- TABLA 5: pedidos
-- Cabecera del pedido (una por compra)
-- ============================================================
CREATE TABLE pedidos (
    pedido_id     SERIAL PRIMARY KEY,
    usuario_id    INT NOT NULL,
    direccion_id  INT NOT NULL,
    estado        VARCHAR(20) NOT NULL DEFAULT 'PENDIENTE'
                  CHECK (estado IN (
                      'PENDIENTE','PAGADO','ENVIADO',
                      'ENTREGADO','CANCELADO'
                  )),
    total         NUMERIC(12,2) NOT NULL CHECK (total >= 0),
    creado_en     TIMESTAMP NOT NULL DEFAULT NOW(),
    actualizado_en TIMESTAMP NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_ped_usuario   FOREIGN KEY (usuario_id)
        REFERENCES usuarios(usuario_id),
    CONSTRAINT fk_ped_direccion FOREIGN KEY (direccion_id)
        REFERENCES direcciones(direccion_id)
);

-- ============================================================
-- TABLA 6: detalle_pedido
-- Líneas de cada pedido (qué productos y en qué cantidad)
-- ============================================================
CREATE TABLE detalle_pedido (
    detalle_id    SERIAL PRIMARY KEY,
    pedido_id     INT NOT NULL,
    producto_id   INT NOT NULL,
    cantidad      INT NOT NULL CHECK (cantidad > 0),
    precio_unit   NUMERIC(12,2) NOT NULL CHECK (precio_unit > 0),
    subtotal      NUMERIC(12,2) GENERATED ALWAYS AS (cantidad * precio_unit) STORED,
    CONSTRAINT fk_det_pedido  FOREIGN KEY (pedido_id)
        REFERENCES pedidos(pedido_id),
    CONSTRAINT fk_det_producto FOREIGN KEY (producto_id)
        REFERENCES productos(producto_id)
);

-- ============================================================
-- TABLA 7: pagos
-- Registro del pago asociado a un pedido
-- ============================================================
CREATE TABLE pagos (
    pago_id       SERIAL PRIMARY KEY,
    pedido_id     INT NOT NULL UNIQUE,
    metodo        VARCHAR(30) NOT NULL
                  CHECK (metodo IN ('TARJETA','PSE','EFECTIVO','NEQUI')),
    estado        VARCHAR(20) NOT NULL DEFAULT 'PENDIENTE'
                  CHECK (estado IN ('PENDIENTE','APROBADO','RECHAZADO','REEMBOLSADO')),
    monto         NUMERIC(12,2) NOT NULL CHECK (monto > 0),
    referencia    VARCHAR(100),
    pagado_en     TIMESTAMP,
    CONSTRAINT fk_pago_pedido FOREIGN KEY (pedido_id)
        REFERENCES pedidos(pedido_id)
);

-- ============================================================
-- ÍNDICES DE OPTIMIZACIÓN
-- ============================================================

-- Catálogo: filtros frecuentes
CREATE INDEX idx_prod_categoria  ON productos(categoria_id);
CREATE INDEX idx_prod_activos    ON productos(activo) WHERE activo = TRUE;
CREATE INDEX idx_prod_stock      ON productos(stock)  WHERE stock > 0;

-- Pedidos por usuario (historial)
CREATE INDEX idx_ped_usuario     ON pedidos(usuario_id);
CREATE INDEX idx_ped_estado      ON pedidos(estado);
CREATE INDEX idx_ped_activos     ON pedidos(estado)
    WHERE estado IN ('PENDIENTE','PAGADO','ENVIADO');

-- Detalle: búsqueda inversa (qué pedidos tienen X producto)
CREATE INDEX idx_det_producto    ON detalle_pedido(producto_id);

-- Pagos pendientes
CREATE INDEX idx_pago_estado     ON pagos(estado) WHERE estado = 'PENDIENTE';

-- ============================================================
-- VISTAS ÚTILES
-- ============================================================

-- Vista: catálogo de productos con categoría
CREATE VIEW v_catalogo AS
SELECT
    p.producto_id,
    c.nombre      AS categoria,
    p.nombre,
    p.descripcion,
    p.precio,
    p.stock,
    CASE WHEN p.stock > 0 THEN 'DISPONIBLE' ELSE 'AGOTADO' END AS disponibilidad
FROM productos p
JOIN categorias c ON c.categoria_id = p.categoria_id
WHERE p.activo = TRUE;

-- Vista: pedidos con detalle de usuario y dirección
CREATE VIEW v_pedidos_resumen AS
SELECT
    p.pedido_id,
    u.email,
    u.nombre || ' ' || u.apellido AS cliente,
    p.estado,
    p.total,
    p.creado_en,
    d.ciudad,
    pg.estado AS estado_pago,
    pg.metodo
FROM pedidos p
JOIN usuarios   u  ON u.usuario_id   = p.usuario_id
JOIN direcciones d ON d.direccion_id = p.direccion_id
LEFT JOIN pagos pg ON pg.pedido_id   = p.pedido_id;

-- Vista: detalle completo de un pedido
CREATE VIEW v_detalle_pedido AS
SELECT
    dp.pedido_id,
    pr.nombre       AS producto,
    dp.cantidad,
    dp.precio_unit,
    dp.subtotal
FROM detalle_pedido dp
JOIN productos pr ON pr.producto_id = dp.producto_id;

