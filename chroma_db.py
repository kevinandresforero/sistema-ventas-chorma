import chromadb
from chromadb.utils import embedding_functions
from db import get_connection
import pandas as pd

CHROMA_DIR = "chroma_store"
COLLECTION_NAME = "productos"

_sentence_ef = embedding_functions.SentenceTransformerEmbeddingFunction(
    model_name="all-MiniLM-L6-v2"
)

_client = None
_collection = None


def _get_client():
    global _client
    if _client is None:
        _client = chromadb.PersistentClient(path=CHROMA_DIR)
    return _client


def _get_collection():
    global _collection
    if _collection is None:
        client = _get_client()
        _collection = client.get_or_create_collection(
            name=COLLECTION_NAME,
            embedding_function=_sentence_ef
        )
    return _collection


def indexar_productos():
    conn = get_connection()
    query = """
    SELECT *
    FROM ecommerce.v_catalogo
    ORDER BY producto_id
    """
    df = pd.read_sql(query, conn)
    conn.close()

    collection = _get_collection()

    textos = []
    ids = []
    metadatos = []

    for _, row in df.iterrows():
        texto = (
            f"{row['nombre']} - {row['descripcion']} - "
            f"Categoría: {row['categoria']}"
        )
        ids.append(str(row["producto_id"]))
        textos.append(texto)
        metadatos.append({
            "producto_id": int(row["producto_id"]),
            "nombre": row["nombre"],
            "categoria": row["categoria"],
            "descripcion": row["descripcion"],
            "precio": float(row["precio"]),
            "stock": int(row["stock"]),
            "disponibilidad": row["disponibilidad"]
        })

    collection.upsert(
        ids=ids,
        documents=textos,
        metadatas=metadatos
    )

    return len(ids)


def buscar_productos(query, top_k=10):
    collection = _get_collection()

    if collection.count() == 0:
        indexar_productos()

    results = collection.query(
        query_texts=[query],
        n_results=top_k
    )

    items = []
    if results["ids"] and results["ids"][0]:
        for i, id_ in enumerate(results["ids"][0]):
            items.append({
                "id": id_,
                "score": results["distances"][0][i],
                "metadata": results["metadatas"][0][i]
            })

    return items


def reindexar():
    global _collection
    client = _get_client()
    try:
        client.delete_collection(COLLECTION_NAME)
    except ValueError:
        pass
    _collection = None
    return indexar_productos()
