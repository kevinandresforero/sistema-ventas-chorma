# E-Commerce — Bases de Datos II

Plataforma e-commerce con **Streamlit** + **PostgreSQL** + **ChromaDB** (búsqueda semántica).

## Requisitos

- Python 3.10+
- PostgreSQL 14+ (corriendo en `localhost:5432`)

## Instalación

```bash
# 1. Clonar y entrar al proyecto
cd PROYECTO_FINAL_BD2

# 2. Crear entorno virtual e instalar dependencias
python3 -m venv venv
source venv/bin/activate       # Linux/Mac
# .\venv\Scripts\activate      # Windows
pip install -r requirements.txt

# 3. Crear la base de datos
psql -U postgres -c "CREATE DATABASE tienda;"

# 4. Ejecutar scripts SQL en orden
psql -U postgres -d tienda -f sqls/Esquema.sql
psql -U postgres -d tienda -f sqls/DatosdePrueba.sql
psql -U postgres -d tienda -f sqls/ACID.sql
```

## Ejecutar

```bash
source venv/bin/activate
streamlit run app.py
```

Abrir **http://localhost:8501**

## Estructura

```
├── app.py              # Entry point — menú lateral
├── db.py               # Conexión a PostgreSQL
├── catalogo.py         # Catálogo de productos + búsqueda textual
├── carrito.py          # Carrito de compras + checkout
├── pedidos.py          # Historial de pedidos por email
├── admin.py            # Dashboard (KPIs, gráficos, top productos)
├── buscador.py         # Búsqueda semántica con ChromaDB
├── chroma_db.py        # Indexación y búsqueda vectorial
├── chroma_store/       # Datos persistentes de ChromaDB
├── assets/             # Imágenes de productos
├── sqls/
│   ├── Esquema.sql     # Schema, tablas, vistas, índices
│   ├── DatosdePrueba.sql
│   └── ACID.sql        # Tipo carrito_item + función crear_pedido
└── requirements.txt
```

## Módulos

| Página | Descripción |
|---|---|
| **Catálogo** | Lista productos con filtro por nombre |
| **Carrito** | Checkout llamando a `crear_pedido()` (ACID) |
| **Mis Pedidos** | Historial por correo electrónico |
| **Búsqueda Inteligente** | Búsqueda semántica con ChromaDB + embeddings |
| **Admin** | Dashboard con métricas, ventas por categoría, top productos |

## Base de datos

- **Schema:** `ecommerce`
- **Motor:** PostgreSQL
- **Función ACID:** `crear_pedido()` — transacción con `SELECT FOR UPDATE` que valida stock, descuenta inventario y registra pago atómicamente.

## Créditos

Proyecto final — Bases de Datos II
