import datetime

from sqlalchemy import (
    JSON,
    Boolean,
    CheckConstraint,
    Column,
    DateTime,
    ForeignKey,
    Integer,
    String,
)
from sqlalchemy.orm import relationship

from app.database import Base


class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    phone_number = Column(String(20), unique=True, index=True, nullable=False)
    full_name = Column(String(100), nullable=False)
    role = Column(String(20), default="buyer", nullable=False)  # 'buyer', 'seller', 'admin'
    created_at = Column(DateTime, default=datetime.datetime.utcnow)

    # Relationships
    lives = relationship("Live", back_populates="seller")
    orders = relationship("Order", back_populates="buyer")

    __table_args__ = (
        CheckConstraint(role.in_(['buyer', 'seller', 'admin']), name='check_user_role'),
    )


class Live(Base):
    __tablename__ = "lives"

    id = Column(Integer, primary_key=True, index=True)
    seller_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    title = Column(String(200), nullable=False)
    stream_key = Column(String(100), unique=True, index=True, nullable=False)
    playback_url = Column(String(500), nullable=True)
    is_active = Column(Boolean, default=True, nullable=False)
    started_at = Column(DateTime, default=datetime.datetime.utcnow)
    ended_at = Column(DateTime, nullable=True)

    # Relationships
    seller = relationship("User", back_populates="lives")
    products = relationship("Product", back_populates="live")
    orders = relationship("Order", back_populates="live")


class Product(Base):
    __tablename__ = "products"

    id = Column(Integer, primary_key=True, index=True)
    live_id = Column(Integer, ForeignKey("lives.id"), nullable=False)
    name = Column(String(100), nullable=False)
    description = Column(String(500), nullable=True)
    price = Column(Integer, nullable=False)  # In FCFA
    stock = Column(Integer, default=1, nullable=False)
    image_url = Column(String(500), nullable=True)
    is_pinned = Column(Boolean, default=False, nullable=False)
    created_at = Column(DateTime, default=datetime.datetime.utcnow)

    # Relationships
    live = relationship("Live", back_populates="products")
    orders = relationship("Order", back_populates="product")

    __table_args__ = (
        CheckConstraint(price >= 0, name='check_product_price'),
        CheckConstraint(stock >= 0, name='check_product_stock'),
    )


class Order(Base):
    __tablename__ = "orders"

    id = Column(Integer, primary_key=True, index=True)
    buyer_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    product_id = Column(Integer, ForeignKey("products.id"), nullable=False)
    live_id = Column(Integer, ForeignKey("lives.id"), nullable=False)
    delivery_name = Column(String(100), nullable=False)
    delivery_phone = Column(String(20), nullable=False)
    delivery_district = Column(String(100), nullable=False)  # e.g., 'Poto-Poto', 'Bacongo'
    status = Column(String(20), default="pending", nullable=False)  # 'pending', 'paid', 'cancelled', 'delivered'
    created_at = Column(DateTime, default=datetime.datetime.utcnow)

    # Relationships
    buyer = relationship("User", back_populates="orders")
    product = relationship("Product", back_populates="orders")
    live = relationship("Live", back_populates="orders")
    transaction = relationship("Transaction", uselist=False, back_populates="order")

    __table_args__ = (
        CheckConstraint(status.in_(['pending', 'paid', 'cancelled', 'delivered']), name='check_order_status'),
    )


class Transaction(Base):
    __tablename__ = "transactions"

    id = Column(Integer, primary_key=True, index=True)
    order_id = Column(Integer, ForeignKey("orders.id"), nullable=False)
    gateway_ref = Column(String(100), unique=True, index=True, nullable=True)  # Idempotency key from provider
    idempotency_key = Column(String(100), unique=True, index=True, nullable=False) # Created by our backend
    amount = Column(Integer, nullable=False)  # In FCFA
    status = Column(String(20), default="pending", nullable=False)  # 'pending', 'successful', 'failed', 'expired'
    provider = Column(String(20), nullable=False)  # 'mtn', 'airtel'
    phone_number = Column(String(20), nullable=False)
    gateway_response = Column(JSON, nullable=True)  # For response audits
    created_at = Column(DateTime, default=datetime.datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.datetime.utcnow, onupdate=datetime.datetime.utcnow)

    # Relationships
    order = relationship("Order", back_populates="transaction")

    __table_args__ = (
        CheckConstraint(amount > 0, name='check_transaction_amount'),
        CheckConstraint(status.in_(['pending', 'successful', 'failed', 'expired']), name='check_transaction_status'),
        CheckConstraint(provider.in_(['mtn', 'airtel']), name='check_transaction_provider'),
    )
