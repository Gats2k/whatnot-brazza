from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.database import get_db
from app.services.momo_gateway import process_payment_success

router = APIRouter(prefix="/payment", tags=["Mobile Money Webhook"])

class MomoWebhookPayload(BaseModel):
    gateway_ref: str
    idempotency_key: str
    status: str  # 'successful', 'failed'

@router.post("/webhook")
async def momo_payment_webhook(
    payload: MomoWebhookPayload,
    db: Session = Depends(get_db)
):
    """
    Simulated Webhook called by the payment aggregator (Cinpay/Fedapay) 
    when MTN or Airtel confirms the Push USSD transaction.
    """
    # Verify signature in production (HMAC header verification)
    # For MVP V1, we verify the presence and status
    if payload.status != "successful":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Le statut de paiement reçu n'est pas valide."
        )

    processed = await process_payment_success(
        db, 
        idempotency_key=payload.idempotency_key, 
        gateway_ref=payload.gateway_ref,
        provider_payload=payload.model_dump()
    )

    if not processed:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Transaction introuvable ou déjà traitée."
        )

    return {"status": "success", "message": "Paiement réconcilié avec succès."}
