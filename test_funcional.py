"""
Prueba funcional del proyecto E-Commerce
Evalúa: DB, ChromaDB, Catálogo, Carrito, Pedidos, Admin
"""

import sys
sys.path.insert(0, "/home/kaforerog/Documentos/U/Bases de Datos II/PROYECTO_FINAL_BD2")

# ============================================================
# 1. PRUEBA BASE DE DATOS
# ============================================================
print("=" * 60)
print("1. PRUEBA: Conexión a PostgreSQL")
print("=" * 60)

from db import get_connection

try:
    conn = get_connection()
    cur = conn.cursor()
    cur.execute("SELECT current_database(), version()")
    db_name, version = cur.fetchone()
    print(f"   ✅ Base: {db_name}")
    print(f"   ✅ Versión: {version.split(',')[0]}")
    cur.close()
except Exception as e:
    print(f"   ❌ Error de conexión: {e}")
    sys.exit(1)

# ============================================================
# 2. PRUEBA ESQUEMA
# ============================================================
print("\n" + "=" * 60)
print("2. PRUEBA: Esquema ecommerce")
print("=" * 60)

try:
    cur = conn.cursor()
    cur.execute("""
        SELECT table_name FROM information_schema.tables
        WHERE table_schema = 'ecommerce'
        ORDER BY table_name
    """)
    tablas = [r[0] for r in cur.fetchall()]
    print(f"   ✅ Tablas encontradas: {', '.join(tablas)}")

    cur.execute("""
        SELECT table_name FROM information_schema.views
        WHERE table_schema = 'ecommerce'
        ORDER BY table_name
    """)
    vistas = [r[0] for r in cur.fetchall()]
    print(f"   ✅ Vistas encontradas: {', '.join(vistas)}")

    cur.execute("SELECT COUNT(*) FROM ecommerce.productos WHERE activo = TRUE")
    cant_prod = cur.fetchone()[0]
    print(f"   ✅ {cant_prod} productos activos en catálogo")

    cur.execute("SELECT COUNT(*) FROM ecommerce.usuarios WHERE activo = TRUE")
    cant_usr = cur.fetchone()[0]
    print(f"   ✅ {cant_usr} usuarios registrados")
    cur.close()
except Exception as e:
    print(f"   ❌ Error en esquema: {e}")
    conn.close()
    sys.exit(1)

# ============================================================
# 3. PRUEBA VISTA v_catalogo
# ============================================================
print("\n" + "=" * 60)
print("3. PRUEBA: Vista v_catalogo")
print("=" * 60)

try:
    cur = conn.cursor()
    cur.execute("SELECT * FROM ecommerce.v_catalogo ORDER BY producto_id")
    rows = cur.fetchall()
    print(f"   ✅ {len(rows)} productos en v_catalogo")
    for r in rows:
        print(f"      - {r[2]:40s} | ${float(r[4]):>8,.0f} | {r[5]:>2} uds | {r[6]}")
    cur.close()
except Exception as e:
    print(f"   ❌ Error en v_catalogo: {e}")

# ============================================================
# 4. PRUEBA VISTA v_pedidos_resumen
# ============================================================
print("\n" + "=" * 60)
print("4. PRUEBA: Vista v_pedidos_resumen")
print("=" * 60)

try:
    cur = conn.cursor()
    cur.execute("SELECT * FROM ecommerce.v_pedidos_resumen ORDER BY pedido_id")
    rows = cur.fetchall()
    print(f"   ✅ {len(rows)} pedidos encontrados")
    for r in rows:
        print(f"      Pedido #{r[0]} | {r[1]:30s} | {r[3]:10s} | ${float(r[4]):>8,.0f}")
    cur.close()
except Exception as e:
    print(f"   ❌ Error en v_pedidos_resumen: {e}")

conn.close()

# ============================================================
# 5. PRUEBA CHROMADB
# ============================================================
print("\n" + "=" * 60)
print("5. PRUEBA: ChromaDB - Indexación y Búsqueda")
print("=" * 60)

try:
    from chroma_db import indexar_productos, buscar_productos

    n = indexar_productos()
    print(f"   ✅ {n} productos indexados en ChromaDB")

    busquedas = [
        "audífonos para música con cancelación de ruido",
        "ropa cómoda para vestir",
        "libros de programación y tecnología",
        "deportes y ejercicio al aire libre",
        "silla cómoda para oficina"
    ]

    for busq in busquedas:
        resultados = buscar_productos(busq, top_k=3)
        print(f"\n   🔍 '{busq}'")
        for r in resultados:
            m = r["metadata"]
            sim = 1 - r["score"]
            print(f"      {sim:.1%} → {m['nombre']}")

    print("\n   ✅ Búsqueda semántica funcionando correctamente")

except Exception as e:
    print(f"   ❌ Error en ChromaDB: {e}")

# ============================================================
# 6. PRUEBA FUNCIÓN crear_pedido
# ============================================================
print("\n" + "=" * 60)
print("6. PRUEBA: Función crear_pedido (ACID)")
print("=" * 60)

try:
    conn = get_connection()
    cur = conn.cursor()

    cur.execute("""
        SELECT * FROM ecommerce.crear_pedido(
            1, 1, 'TARJETA',
            ARRAY[
                ROW(5, 2)::ecommerce.carrito_item,
                ROW(13, 1)::ecommerce.carrito_item
            ]
        )
    """)
    ok, pedido_id, mensaje = cur.fetchone()
    if ok:
        print(f"   ✅ Pedido #{pedido_id} creado: {mensaje}")
    else:
        print(f"   ℹ️  {mensaje}")

    cur.close()
    conn.close()
except Exception as e:
    print(f"   ❌ Error en crear_pedido: {e}")

# ============================================================
# 7. PRUEBA IMPORTACIÓN MÓDULOS
# ============================================================
print("\n" + "=" * 60)
print("7. PRUEBA: Importación de módulos")
print("=" * 60)

modulos = [
    ("catalogo", "mostrar_catalogo"),
    ("carrito", "mostrar_carrito"),
    ("pedidos", "mostrar_pedidos"),
    ("admin", "mostrar_admin"),
    ("buscador", "mostrar_buscador"),
    ("chroma_db", "indexar_productos"),
]

for modulo, funcion in modulos:
    try:
        exec(f"from {modulo} import {funcion}")
        print(f"   ✅ {modulo}.{funcion}")
    except Exception as e:
        print(f"   ❌ {modulo}.{funcion}: {e}")

print("\n" + "=" * 60)
print("✅ PRUEBA FUNCIONAL COMPLETADA")
print("=" * 60)
