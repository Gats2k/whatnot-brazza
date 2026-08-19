from sqlalchemy import create_engine
from sqlalchemy.orm import declarative_base, sessionmaker

from app.config import settings

try:
    # Try connecting to PostgreSQL
    engine = create_engine(settings.DATABASE_URL)
    with engine.connect() as conn:
        pass
    print("[DATABASE] Connecté avec succès à PostgreSQL.")
except Exception as e:
    print(f"[DATABASE NOTICE] PostgreSQL non accessible ({e}). Bascule automatique sur SQLite local.")
    sqlite_url = "sqlite:///./whatnot_brazza.db"
    engine = create_engine(sqlite_url, connect_args={"check_same_thread": False})

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base = declarative_base()

def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
