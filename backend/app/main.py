from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.config import settings
from app.database import Base, engine
from app.routers import auth, lives, orders, payment, products, websockets

# Initialize PostgreSQL Database tables on startup
try:
    Base.metadata.create_all(bind=engine)
    print("[DATABASE] Tables PostgreSQL créées ou déjà existantes.")
except Exception as e:
    print(f"[DATABASE ERROR] Échec de la création des tables : {e}")

app = FastAPI(
    title=settings.PROJECT_NAME,
    description="Backend API pour le MVP de Livestream Shopping Whatnot Brazza (Brazzaville, Congo)",
    version="1.0.0",
    openapi_url=f"{settings.API_V1_STR}/openapi.json"
)

# CORS Middleware configuration (crucial for Flutter/web clients)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Include Routers
app.include_router(auth.router, prefix=settings.API_V1_STR)
app.include_router(lives.router, prefix=settings.API_V1_STR)
app.include_router(products.router, prefix=settings.API_V1_STR)
app.include_router(orders.router, prefix=settings.API_V1_STR)
app.include_router(payment.router, prefix=settings.API_V1_STR)
app.include_router(websockets.router) # WebSocket paths don't typically need prefix

@app.get("/", tags=["Root"])
def root():
    return {
        "status": "online",
        "project": settings.PROJECT_NAME,
        "location": "Brazzaville, Congo",
        "description": "Prêt pour le live shopping !"
    }
