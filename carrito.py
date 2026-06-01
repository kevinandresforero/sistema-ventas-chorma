import streamlit as st
import pandas as pd
from db import get_connection


def mostrar_carrito():

    st.title("Carrito de Compras")

    carrito = st.session_state.carrito

    if len(carrito) == 0:
        st.info("No hay productos en el carrito")
        return

    total = 0

    for i, item in enumerate(carrito):

        precio = float(item["precio"])
        cantidad = int(item["cantidad"])

        subtotal = precio * cantidad
        total += subtotal

        col1, col2 = st.columns([5,1])

        with col1:

            st.write(
                f"{item['nombre']} | "
                f"{cantidad} x "
                f"${precio:,.0f} = "
                f"${subtotal:,.0f}"
            )

        with col2:

            if st.button(
                "❌",
                key=f"eliminar_{i}"
            ):

                st.session_state.carrito.pop(i)
                st.rerun()

    if st.button("Vaciar carrito :("):

        st.session_state.carrito = []
        st.rerun()

    st.divider()

    st.subheader(
        f"Total: ${total:,.0f}"
    )

    usuario_id = st.number_input(
        "Usuario ID",
        min_value=1,
        value=1
    )

    direccion_id = st.number_input(
        "Dirección ID",
        min_value=1,
        value=1
    )

    metodo_pago = st.selectbox(
        "Método de Pago",
        [
            "TARJETA",
            "PSE",
            "EFECTIVO",
            "NEQUI"
        ]
    )

    if st.button("Finalizar Compra"):

        try:

            conn = get_connection()
            cur = conn.cursor()

            items_sql = []

            for item in carrito:

                items_sql.append(
                    f"ROW({item['producto_id']},"
                    f"{item['cantidad']})"
                    f"::ecommerce.carrito_item"
                )

            array_sql = ",".join(items_sql)

            query = f"""
            SELECT *
            FROM ecommerce.crear_pedido(
                %s,
                %s,
                %s,
                ARRAY[{array_sql}]
            )
            """

            cur.execute(
                query,
                (
                    usuario_id,
                    direccion_id,
                    metodo_pago
                )
            )

            resultado = cur.fetchone()

            conn.commit()

            if resultado["ok"]:

                st.success(
                    resultado["mensaje"]
                )

                st.session_state.carrito = []

            else:

                st.error(
                    resultado["mensaje"]
                )

            cur.close()
            conn.close()

        except Exception as e:

            st.error(str(e))