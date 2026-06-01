import streamlit as st
import pandas as pd
from db import get_connection


def mostrar_pedidos():

    st.title("Mis Pedidos")

    email = st.text_input(
        "Correo del usuario"
    )

    if not email:
        return

    conn = get_connection()

    query = """
    SELECT
        r.pedido_id,
        r.estado,
        r.total,
        r.creado_en,
        r.estado_pago,
        r.metodo,
        (
            SELECT COUNT(*)
            FROM ecommerce.detalle_pedido dp
            WHERE dp.pedido_id = r.pedido_id
        ) AS items
    FROM ecommerce.v_pedidos_resumen r
    WHERE r.email = %s
    ORDER BY r.creado_en DESC
    """

    df = pd.read_sql(
        query,
        conn,
        params=[email]
    )

    conn.close()

    if df.empty:
        st.warning(
            "No se encontraron pedidos"
        )
        return

    st.dataframe(
        df,
        width='stretch'
    )

    pedido_id = st.number_input(
        "Ver detalle pedido",
        min_value=1,
        value=1
    )

    if st.button("Consultar Pedido"):

        conn = get_connection()

        detalle_query = """
        SELECT
            dp.pedido_id,
            pr.nombre AS producto,
            dp.cantidad,
            dp.precio_unit,
            dp.subtotal
        FROM ecommerce.detalle_pedido dp
        JOIN ecommerce.productos pr
            ON pr.producto_id = dp.producto_id
        WHERE dp.pedido_id = %s
        """

        detalle = pd.read_sql(
            detalle_query,
            conn,
            params=[pedido_id]
        )

        conn.close()

        st.subheader(
            f"Pedido #{pedido_id}"
        )

        st.dataframe(
            detalle,
            width='stretch'
        )