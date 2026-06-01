import streamlit as st
import pandas as pd
from db import get_connection

imagenes = {
    11: "assets/colchoneta.jpg",
    10: "assets/tennis.jpg",
    2: "assets/audifonos.jpg",
    4: "assets/cargador.jpg",
    3: "assets/laptop.jpg",
    1: "assets/celular.jpg",
    9: "assets/lampara.jpg",
    8: "assets/silla.jpg",
    13: "assets/clean.jpg",
    12: "assets/fundamentos.jpg",
    5: "assets/camiseta.jpg",
    6: "assets/jeans.jpg"
}

def mostrar_catalogo():

    conn = get_connection()

    query = """
    SELECT *
    FROM ecommerce.v_catalogo
    WHERE disponibilidad='DISPONIBLE'
    ORDER BY categoria,nombre
    """

    df = pd.read_sql(query, conn)

    #df["precio"] = pd.to_numeric(df["precio"])
    #df["stock"] = pd.to_numeric(df["stock"])

    st.title("Catálogo")

    busqueda = st.text_input("Buscar")

    if busqueda:

        df = df[
            df["nombre"].str.contains(
                busqueda,
                case=False
            )
        ]

    for _, row in df.iterrows():

        with st.container(border=True):

            col1, col2 = st.columns([1,2])

            with col1:

                try:
                    imagen = imagenes.get(
                        row["producto_id"],
                        "assets/default.jpg"
                    )

                    st.image(
                        imagen,
                        width='stretch'
                    )

                except:
                    st.image(
                        "https://placehold.co/300x300"
                    )

            with col2:

                st.subheader(row["nombre"])

                st.caption(row["categoria"])

                st.write(row["descripcion"])

                st.markdown(
                    f"### $ {float(row['precio']):,.0f}"
                )

                stock = int(row["stock"])

                if stock > 10:
                    st.success(f"Stock disponible: {stock}")
                elif stock > 0:
                    st.warning(f"Últimas unidades: {stock}")
                else:
                    st.error("❌ Agotado")

                cantidad = st.number_input(
                    "Cantidad",
                    min_value=1,
                    max_value=max(1, stock),
                    value=1,
                    key=f"cant_{row['producto_id']}"
                )

                if st.button(
                    "Agregar al carrito",
                    key=f"btn_{row['producto_id']}",
                    disabled=(stock == 0)
                ):

                    st.session_state.carrito.append(
                        {
                            "producto_id": row["producto_id"],
                            "nombre": row["nombre"],
                            "precio": row["precio"],
                            "cantidad": cantidad
                        }
                    )

                    st.success("Agregado")