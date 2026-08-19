import asyncio

import jwt
from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app import crud, models, schemas
from app.config import settings
from app.database import SessionLocal, get_db
from app.routers.auth import get_current_user
from app.services.momo_gateway import momo_gateway, process_payment_success

router = APIRouter(tags=["Orders & Payments"])

async def simulate_operator_callback(idempotency_key: str, gateway_ref: str):
    """
    Background task simulating MTN or Airtel sending a payment confirmation Webhook
    after the customer enters their PIN.
    """
    await asyncio.sleep(5)  # Wait 5 seconds to mimic user typing PIN
    db = SessionLocal()
    try:
        await process_payment_success(db, idempotency_key=idempotency_key, gateway_ref=gateway_ref)
    except Exception as e:
        print(f"[MOMO SIMULATOR ERROR] Callback simulation failed: {e}")
    finally:
        db.close()


@router.post("/orders", response_model=schemas.OrderOut, status_code=status.HTTP_201_CREATED)
async def place_order(
    order_in: schemas.OrderCreate,
    background_tasks: BackgroundTasks,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    # Validate payment phone format
    if not order_in.payment_phone.startswith("+242"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Le numéro de paiement doit commencer par le code pays +242 (Congo)."
        )

    try:
        # Create order with SELECT FOR UPDATE on product stock
        db_order = crud.create_order_with_lock(db, order_in, buyer_id=current_user.id)
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e)
        )

    # Initiate simulated Push USSD
    tx = db_order.transaction
    gateway_ref = momo_gateway.initiate_ussd_push(
        phone_number=tx.phone_number,
        amount=tx.amount,
        provider=tx.provider,
        idempotency_key=tx.idempotency_key
    )

    # Save gateway reference
    crud.update_transaction_status(
        db, 
        transaction_id=tx.id, 
        status="pending", 
        gateway_ref=gateway_ref
    )

    # Queue the background simulation of the MTN/Airtel webhook callback
    background_tasks.add_task(simulate_operator_callback, tx.idempotency_key, gateway_ref)

    # Refresh order representation
    db.refresh(db_order)
    return db_order


@router.get("/orders/{order_id}", response_model=schemas.OrderOut)
def read_order(order_id: int, db: Session = Depends(get_db), current_user: models.User = Depends(get_current_user)):
    db_order = crud.get_order(db, order_id)
    if not db_order:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Commande introuvable."
        )
    
    # Check permissions (only buyer, live owner, or admin can read)
    db_live = crud.get_live(db, db_order.live_id)
    if db_order.buyer_id != current_user.id and db_live.seller_id != current_user.id and current_user.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Vous n'avez pas l'autorisation de voir cette commande."
        )
    return db_order


@router.get("/orders/{order_id}/delivery-qr")
def generate_delivery_qr(
    order_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    """
    Generates a secure signed token representing the delivery confirmation QR code.
    Accessible only by the buyer.
    """
    db_order = crud.get_order(db, order_id)
    if not db_order:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Commande introuvable."
        )
        
    if db_order.buyer_id != current_user.id and current_user.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Seul l'acheteur de la commande peut générer ce QR Code."
        )
        
    if db_order.status != "paid":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Impossible de livrer une commande au statut : {db_order.status}. Le paiement doit d'abord être confirmé."
        )

    import time
    # Generate a signed JWT payload
    payload = {
        "order_id": db_order.id,
        "buyer_id": db_order.buyer_id,
        "action": "confirm_delivery",
        "timestamp": time.time()
    }
    
    qr_token = jwt.encode(payload, settings.QR_SECRET_KEY, algorithm="HS256")
    return {"qr_token": qr_token}


class QRVerificationRequest(schemas.BaseModel):
    qr_token: str

@router.post("/orders/{order_id}/verify-delivery")
def verify_delivery(
    order_id: int,
    payload_in: QRVerificationRequest,
    db: Session = Depends(get_db)
):
    """
    Webhook/Endpoint used by the delivery driver to scan the customer's QR code.
    Decrypts the token, validates the order, updates the status to 'delivered' and releases the escrow.
    """
    try:
        decoded_payload = jwt.decode(payload_in.qr_token, settings.QR_SECRET_KEY, algorithms=["HS256"])
    except jwt.PyJWTError:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="QR Code invalide ou altéré."
        )
        
    token_order_id = decoded_payload.get("order_id")
    if token_order_id != order_id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Le QR Code ne correspond pas à cette commande."
        )

    db_order = crud.get_order(db, order_id)
    if not db_order:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Commande introuvable."
        )
        
    if db_order.status != "paid":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"La commande ne peut pas être livrée car elle est au statut : {db_order.status}."
        )

    # Update order status to delivered (releases escrow)
    crud.update_order_status(db, order_id=order_id, status="delivered")
    
    return {
        "status": "delivered",
        "message": "Livraison validée avec succès via QR Code ! Le séquestre est libéré pour le vendeur."
    }
