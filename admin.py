import streamlit as st
import pandas as pd
import plotly.express as px

from db import get_connection


def mostrar_admin():

    st.title("Dashboard Administrativo")

    conn = get_connection()

    # ======================
    # MÉTRICAS
    # ======================

    query_stats = """
    SELECT
        (SELECT COUNT(*)
         FROM ecommerce.productos
         WHERE activo = TRUE)
            AS total_productos,

        (SELECT COUNT(*)
         FROM ecommerce.usuarios
         WHERE activo = TRUE)
            AS total_usuarios,

        (SELECT COUNT(*)
         FROM ecommerce.pedidos
         WHERE estado='PENDIENTE')
            AS pedidos_pendientes,

        (SELECT COUNT(*)
         FROM ecommerce.pedidos
         WHERE estado='PAGADO')
            AS pedidos_pagados,

        (SELECT COALESCE(SUM(monto),0)
         FROM ecommerce.pagos
         WHERE estado='APROBADO')
            AS ingresos_totales,

        (SELECT COUNT(*)
         FROM ecommerce.productos
         WHERE stock=0)
            AS productos_agotados
    """

    stats = pd.read_sql(
        query_stats,
        conn
    )

    stats = stats.iloc[0]

    c1, c2, c3 = st.columns(3)

    c1.metric(
        "Productos",
        int(stats["total_productos"])
    )

    c2.metric(
        "Usuarios",
        int(stats["total_usuarios"])
    )

    c3.metric(
        "Pendientes",
        int(stats["pedidos_pendientes"])
    )

    c1, c2, c3 = st.columns(3)

    c1.metric(
        "Pagados",
        int(stats["pedidos_pagados"])
    )

    c2.metric(
        "Ingresos",
        f"${stats['ingresos_totales']:,.0f}"
    )

    c3.metric(
        "Agotados",
        int(stats["productos_agotados"])
    )

    st.divider()

    # ======================
    # VENTAS POR CATEGORIA
    # ======================

    query_cat = """
    SELECT
        c.nombre AS categoria,
        SUM(dp.cantidad)
            AS unidades_vendidas,
        SUM(dp.subtotal)
            AS ingresos
    FROM ecommerce.detalle_pedido dp
    JOIN ecommerce.productos p
        ON p.producto_id = dp.producto_id
    JOIN ecommerce.categorias c
        ON c.categoria_id = p.categoria_id
    JOIN ecommerce.pedidos pe
        ON pe.pedido_id = dp.pedido_id
    WHERE pe.estado <> 'CANCELADO'
    GROUP BY c.nombre
    ORDER BY ingresos DESC
    """

    df_cat = pd.read_sql(
        query_cat,
        conn
    )

    fig = px.bar(
        df_cat,
        x="categoria",
        y="ingresos",
        title="Ventas por Categoría"
    )

    st.plotly_chart(
        fig,
        width='stretch'
    )

    # ======================
    # TOP PRODUCTOS
    # ======================

    query_top = """
    SELECT
        p.nombre,
        SUM(dp.cantidad)
            AS unidades_vendidas,
        SUM(dp.subtotal)
            AS ingresos_generados
    FROM ecommerce.detalle_pedido dp
    JOIN ecommerce.productos p
        ON p.producto_id = dp.producto_id
    JOIN ecommerce.pedidos pe
        ON pe.pedido_id = dp.pedido_id
    WHERE pe.estado <> 'CANCELADO'
    GROUP BY p.producto_id,p.nombre
    ORDER BY unidades_vendidas DESC
    LIMIT 5
    """

    df_top = pd.read_sql(
        query_top,
        conn
    )

    st.subheader(
        "Top Productos"
    )

    st.dataframe(
        df_top,
        width='stretch'
    )

    conn.close()