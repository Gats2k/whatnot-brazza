import datetime
import uuid

from sqlalchemy.orm import Session

from app import models, schemas


# --- USER CRUD ---
def get_user(db: Session, user_id: int):
    return db.query(models.User).filter(models.User.id == user_id).first()

def get_user_by_phone(db: Session, phone_number: str):
    return db.query(models.User).filter(models.User.phone_number == phone_number).first()

def create_user(db: Session, user: schemas.UserCreate):
    db_user = models.User(
        phone_number=user.phone_number,
        full_name=user.full_name,
        role=user.role or "buyer"
    )
    db.add(db_user)
    db.commit()
    db.refresh(db_user)
    return db_user


# --- LIVE CRUD ---
def get_live(db: Session, live_id: int):
    return db.query(models.Live).filter(models.Live.id == live_id).first()

def get_active_lives(db: Session):
    return db.query(models.Live).filter(models.Live.is_active == True).all()

def create_live(db: Session, live: schemas.LiveCreate, seller_id: int):
    # Mocking a stream key and playbacks url (Amazon IVS mocks)
    stream_key = f"sk_brazza_{uuid.uuid4().hex[:12]}"
    playback_url = f"https://mock-ivs-playback.brazza.live/{uuid.uuid4().hex[:8]}/manifest.m3u8"
    
    db_live = models.Live(
        seller_id=seller_id,
        title=live.title,
        stream_key=stream_key,
        playback_url=playback_url,
        is_active=True
    )
    db.add(db_live)
    db.commit()
    db.refresh(db_live)
    return db_live

def end_live(db: Session, live_id: int):
    db_live = get_live(db, live_id)
    if db_live:
        db_live.is_active = False
        db_live.ended_at = datetime.datetime.utcnow()
        db.commit()
        db.refresh(db_live)
    return db_live


# --- PRODUCT CRUD ---
def get_product(db: Session, product_id: int):
    return db.query(models.Product).filter(models.Product.id == product_id).first()

def get_live_products(db: Session, live_id: int):
    return db.query(models.Product).filter(models.Product.live_id == live_id).all()

def create_product(db: Session, product: schemas.ProductCreate, live_id: int):
    db_product = models.Product(
        live_id=live_id,
        name=product.name,
        description=product.description,
        price=product.price,
        stock=product.stock,
        image_url=product.image_url,
        is_pinned=False
    )
    db.add(db_product)
    db.commit()
    db.refresh(db_product)
    return db_product

def pin_product(db: Session, product_id: int, live_id: int):
    # Unpin other products of this live first
    db.query(models.Product).filter(
        models.Product.live_id == live_id
    ).update({models.Product.is_pinned: False})
    
    # Pin selected product
    db_product = get_product(db, product_id)
    if db_product:
        db_product.is_pinned = True
        db.commit()
        db.refresh(db_product)
    return db_product

def unpin_product(db: Session, product_id: int):
    db_product = get_product(db, product_id)
    if db_product:
        db_product.is_pinned = False
        db.commit()
        db.refresh(db_product)
    return db_product


# --- ORDER & TRANSACTION CRUD (WITH LOCKING) ---
def get_order(db: Session, order_id: int):
    return db.query(models.Order).filter(models.Order.id == order_id).first()

def create_order_with_lock(db: Session, order_in: schemas.OrderCreate, buyer_id: int) -> models.Order:
    # 1. Pessimistic Lock on the Product
    try:
        product = db.query(models.Product).filter(
            models.Product.id == order_in.product_id
        ).with_for_update().first()
    except Exception:
        db.rollback()
        product = db.query(models.Product).filter(
            models.Product.id == order_in.product_id
        ).first()

    if not product:
        raise ValueError("Produit introuvable")

    if product.stock <= 0:
        raise ValueError("Désolé, cet article a déjà été acheté à l'instant !")

    # 2. Reserve stock (decrement by 1)
    product.stock -= 1
    
    # 3. Create the Order in 'pending' state
    db_order = models.Order(
        buyer_id=buyer_id,
        product_id=product.id,
        live_id=product.live_id,
        delivery_name=order_in.delivery_name,
        delivery_phone=order_in.delivery_phone,
        delivery_district=order_in.delivery_district,
        status="pending"
    )
    db.add(db_order)
    db.flush()  # Populates db_order.id

    # 4. Create Transaction with unique backend idempotency key
    idempotency_key = f"idemp_{db_order.id}_{uuid.uuid4().hex[:8]}"
    db_transaction = models.Transaction(
        order_id=db_order.id,
        amount=product.price,
        status="pending",
        provider=order_in.payment_provider,
        phone_number=order_in.payment_phone,
        idempotency_key=idempotency_key
    )
    db.add(db_transaction)
    db.commit()
    db.refresh(db_order)
    return db_order

def get_transaction_by_idempotency_key(db: Session, idempotency_key: str):
    return db.query(models.Transaction).filter(models.Transaction.idempotency_key == idempotency_key).first()

def get_transaction_by_gateway_ref(db: Session, gateway_ref: str):
    return db.query(models.Transaction).filter(models.Transaction.gateway_ref == gateway_ref).first()

def update_order_status(db: Session, order_id: int, status: str):
    db_order = get_order(db, order_id)
    if db_order:
        db_order.status = status
        db.commit()
        db.refresh(db_order)
    return db_order

def update_transaction_status(
    db: Session, transaction_id: int, status: str,
    gateway_ref: str | None = None, gateway_response: dict | None = None
):
    db_tx = db.query(models.Transaction).filter(models.Transaction.id == transaction_id).first()
    if db_tx:
        db_tx.status = status
        if gateway_ref:
            db_tx.gateway_ref = gateway_ref
        if gateway_response:
            db_tx.gateway_response = gateway_response
        db.commit()
        db.refresh(db_tx)
    return db_tx
