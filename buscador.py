import streamlit as st
from chroma_db import buscar_productos
from catalogo import imagenes


def mostrar_buscador():
    st.title("Búsqueda Inteligente")
    st.caption("Búsqueda semántica con ChromaDB + IA")

    col1, col2 = st.columns([3, 1])
    with col1:
        query = st.text_input(
            "¿Qué estás buscando?",
            placeholder="Ej: audífonos cómodos para música, laptop para programar..."
        )
    with col2:
        top_k = st.slider("Resultados", 3, 20, 10)

    if not query:
        st.info("Escribe lo que buscas con tus propias palabras. No es necesario usar palabras exactas.")
        return

    with st.spinner("Buscando..."):
        resultados = buscar_productos(query, top_k=top_k)

    if not resultados:
        st.warning("No se encontraron productos similares.")
        return

    st.success(f"Se encontraron {len(resultados)} resultados")

    for item in resultados:
        meta = item["metadata"]
        score = item["score"]

        with st.container(border=True):
            cols = st.columns([1, 3])

            with cols[0]:
                imagen = imagenes.get(
                    meta["producto_id"],
                    "assets/default.jpg"
                )
                try:
                    st.image(imagen, width='stretch')
                except Exception:
                    st.image("https://placehold.co/300x300")

            with cols[1]:
                st.subheader(meta["nombre"])
                st.caption(f"{meta['categoria']}  ·  Similitud: {1 - score:.2%}")

                st.write(meta["descripcion"])

                st.markdown(f"### $ {float(meta['precio']):,.0f}")

                stock = int(meta["stock"])

                if stock > 10:
                    st.success(f"Stock disponible: {stock}")
                elif stock > 0:
                    st.warning(f"Últimas unidades: {stock}")
                else:
                    st.error("Agotado")

                cantidad = st.number_input(
                    "Cantidad",
                    min_value=1,
                    max_value=max(1, stock),
                    value=1,
                    key=f"bsc_cant_{meta['producto_id']}"
                )

                if st.button(
                    "Agregar al carrito",
                    key=f"bsc_btn_{meta['producto_id']}",
                    disabled=(stock == 0)
                ):
                    st.session_state.carrito.append({
                        "producto_id": meta["producto_id"],
                        "nombre": meta["nombre"],
                        "precio": meta["precio"],
                        "cantidad": cantidad
                    })
                    st.success("Agregado")
