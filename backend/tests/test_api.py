import os
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
import jwt

from app.database import Base, get_db
from app.main import app as fastapi_app
from app.config import settings

# Use a local SQLite file for testing
SQLALCHEMY_DATABASE_URL = "sqlite:///./test.db"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL, connect_args={"check_same_thread": False}
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

# Clean database before tests
if os.path.exists("./test.db"):
    os.remove("./test.db")

Base.metadata.create_all(bind=engine)

def override_get_db():
    try:
        db = TestingSessionLocal()
        yield db
    finally:
        db.close()

fastapi_app.dependency_overrides[get_db] = override_get_db

import app.routers.orders
import app.database
app.routers.orders.SessionLocal = TestingSessionLocal
app.database.SessionLocal = TestingSessionLocal

client = TestClient(fastapi_app)


def test_root():
    response = client.get("/")
    assert response.status_code == 200
    assert response.json()["status"] == "online"


def test_full_workflow():
    # 1. Register a Seller and a Buyer
    seller_phone = "+242061111111"
    buyer_phone = "+242052222222"

    reg_seller = client.post("/api/v1/auth/register", json={
        "phone_number": seller_phone,
        "full_name": "Maman Julie",
        "role": "seller"
    })
    assert reg_seller.status_code == 200

    reg_buyer = client.post("/api/v1/auth/register", json={
        "phone_number": buyer_phone,
        "full_name": "Moussa Brazza",
        "role": "buyer"
    })
    assert reg_buyer.status_code == 200

    # 2. Login both to acquire JWT tokens
    login_seller = client.post("/api/v1/auth/login", json={"phone_number": seller_phone})
    assert login_seller.status_code == 200
    seller_token = login_seller.json()["access_token"]
    seller_headers = {"Authorization": f"Bearer {seller_token}"}

    login_buyer = client.post("/api/v1/auth/login", json={"phone_number": buyer_phone})
    assert login_buyer.status_code == 200
    buyer_token = login_buyer.json()["access_token"]
    buyer_headers = {"Authorization": f"Bearer {buyer_token}"}

    # 3. Create a Live Stream (Seller)
    live_res = client.post("/api/v1/lives", json={"title": "Friperie chic Poto-Poto"}, headers=seller_headers)
    assert live_res.status_code == 200
    live_id = live_res.json()["id"]

    # 4. Add a product to the live (Seller)
    prod_res = client.post(f"/api/v1/lives/{live_id}/products", json={
        "name": "Veste Zara",
        "description": "Veste en très bon état importée de Paris",
        "price": 15000,
        "stock": 1,
        "image_url": "https://brazza-bucket.s3.amazonaws.com/veste.jpg"
    }, headers=seller_headers)
    assert prod_res.status_code == 200
    product_id = prod_res.json()["id"]

    # Check listing products of live
    prods_list = client.get(f"/api/v1/lives/{live_id}/products")
    assert prods_list.status_code == 200
    assert len(prods_list.json()) == 1

    # Pin product
    pin_res = client.post(f"/api/v1/products/{product_id}/pin", headers=seller_headers)
    assert pin_res.status_code == 200
    assert pin_res.json()["is_pinned"] is True

    # 5. Place an Order (Buyer)
    order_res = client.post("/api/v1/orders", json={
        "product_id": product_id,
        "delivery_name": "Moussa Brazza",
        "delivery_phone": "+242052222222",
        "delivery_district": "Bacongo",
        "payment_provider": "mtn",
        "payment_phone": "+242065555555"
    }, headers=buyer_headers)
    assert order_res.status_code == 201
    order_data = order_res.json()
    order_id = order_data["id"]
    idempotency_key = order_data["transaction"]["idempotency_key"]
    gateway_ref = order_data["transaction"]["gateway_ref"]

    assert order_data["status"] == "pending"
    assert order_data["transaction"]["status"] == "pending"

    # Verify Stock is now 0 (Pessimistic lock worked)
    prod_check = client.get(f"/api/v1/lives/{live_id}/products")
    assert prod_check.json()[0]["stock"] == 0

    # Trying to buy again should fail (double selling prevention)
    double_order = client.post("/api/v1/orders", json={
        "product_id": product_id,
        "delivery_name": "Autre Acheteur",
        "delivery_phone": "+242069999999",
        "delivery_district": "Talangaï",
        "payment_provider": "airtel",
        "payment_phone": "+242044444444"
    }, headers=buyer_headers)
    assert double_order.status_code == 400
    assert "déjà été acheté" in double_order.json()["detail"]

    # 6. Simulate payment webhook callback
    webhook_res = client.post("/api/v1/payment/webhook", json={
        "gateway_ref": gateway_ref,
        "idempotency_key": idempotency_key,
        "status": "successful"
    })
    assert webhook_res.status_code == 200

    # Verify Order is now PAID
    order_check = client.get(f"/api/v1/orders/{order_id}", headers=buyer_headers)
    assert order_check.status_code == 200
    assert order_check.json()["status"] == "paid"
    assert order_check.json()["transaction"]["status"] == "successful"

    # 7. Generate Delivery QR Code (Buyer)
    qr_res = client.get(f"/api/v1/orders/{order_id}/delivery-qr", headers=buyer_headers)
    assert qr_res.status_code == 200
    qr_token = qr_res.json()["qr_token"]

    # Decode and check QR token payload
    decoded = jwt.decode(qr_token, settings.QR_SECRET_KEY, algorithms=["HS256"])
    assert decoded["order_id"] == order_id
    assert decoded["buyer_id"] == reg_buyer.json()["id"]

    # 8. Verify delivery (Driver scan simulation)
    delivery_res = client.post(f"/api/v1/orders/{order_id}/verify-delivery", json={
        "qr_token": qr_token
    })
    assert delivery_res.status_code == 200
    assert delivery_res.json()["status"] == "delivered"

    # Verify final Order status
    final_order = client.get(f"/api/v1/orders/{order_id}", headers=buyer_headers)
    assert final_order.json()["status"] == "delivered"
