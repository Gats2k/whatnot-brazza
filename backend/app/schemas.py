from datetime import datetime

from pydantic import BaseModel, Field


# --- USER SCHEMAS ---
class UserBase(BaseModel):
    phone_number: str = Field(..., description="Format: +242XXXXXXXXX")
    full_name: str

class UserCreate(UserBase):
    role: str | None = "buyer"

class UserLogin(BaseModel):
    phone_number: str

class User(UserBase):
    id: int
    role: str
    created_at: datetime

    class Config:
        from_attributes = True

class Token(BaseModel):
    access_token: str
    token_type: str

class TokenData(BaseModel):
    phone_number: str | None = None
    role: str | None = None


# --- LIVE SCHEMAS ---
class LiveBase(BaseModel):
    title: str

class LiveCreate(LiveBase):
    pass

class Live(LiveBase):
    id: int
    seller_id: int
    stream_key: str
    playback_url: str | None = None
    is_active: bool
    started_at: datetime
    ended_at: datetime | None = None

    class Config:
        from_attributes = True


# --- PRODUCT SCHEMAS ---
class ProductBase(BaseModel):
    name: str
    description: str | None = None
    price: int = Field(..., ge=0, description="Price in FCFA")
    stock: int = Field(1, ge=0)
    image_url: str | None = None

class ProductCreate(ProductBase):
    pass

class Product(ProductBase):
    id: int
    live_id: int
    is_pinned: bool
    created_at: datetime

    class Config:
        from_attributes = True


# --- ORDER SCHEMAS ---
class OrderBase(BaseModel):
    product_id: int
    delivery_name: str
    delivery_phone: str
    delivery_district: str = Field(..., description="Quartier de livraison (ex: Bacongo, Poto-Poto)")
    payment_provider: str = Field(..., description="'mtn' or 'airtel'")
    payment_phone: str = Field(..., description="Phone number to debit via USSD Push")

class OrderCreate(OrderBase):
    pass

class Order(BaseModel):
    id: int
    buyer_id: int
    product_id: int
    live_id: int
    delivery_name: str
    delivery_phone: str
    delivery_district: str
    status: str
    created_at: datetime

    class Config:
        from_attributes = True


# --- TRANSACTION SCHEMAS ---
class TransactionBase(BaseModel):
    order_id: int
    amount: int
    provider: str
    phone_number: str

class Transaction(TransactionBase):
    id: int
    gateway_ref: str | None = None
    idempotency_key: str
    status: str
    created_at: datetime
    updated_at: datetime

    class Config:
        from_attributes = True


# --- COMPOSITE RESPONSE SCHEMAS ---
class OrderOut(Order):
    transaction: Transaction | None = None

    class Config:
        from_attributes = True

class LiveDetail(Live):
    seller: User
    products: list[Product] = []

    class Config:
        from_attributes = True
