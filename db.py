import psycopg2
from psycopg2.extras import DictCursor

def get_connection():
    return psycopg2.connect(
        host="127.0.0.1",
        database="tienda",
        user="postgres",
        cursor_factory=DictCursor
    )