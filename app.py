import streamlit as st
from catalogo import mostrar_catalogo
from carrito import mostrar_carrito
from pedidos import mostrar_pedidos
from admin import mostrar_admin
from buscador import mostrar_buscador

st.set_page_config(
    page_title="E-Commerce",
    layout="wide"
)

if "carrito" not in st.session_state:
    st.session_state.carrito = []

pagina = st.sidebar.radio(
    "Menú",
    [
        "Catálogo",
        "Carrito",
        "Mis Pedidos",
        "Búsqueda Inteligente",
        "Admin"
    ]
)

if pagina == "Catálogo":
    mostrar_catalogo()

elif pagina == "Carrito":
    mostrar_carrito()

elif pagina == "Mis Pedidos":
    mostrar_pedidos()

elif pagina == "Búsqueda Inteligente":
    mostrar_buscador()

elif pagina == "Admin":
    mostrar_admin()