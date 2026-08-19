import uuid

from sqlalchemy.orm import Session

from app import crud
from app.connection_manager import manager


class MobileMoneyGateway:
    def __init__(self):
        pass

    def initiate_ussd_push(self, phone_number: str, amount: int, provider: str, idempotency_key: str) -> str:
        """
        Simulates sending a request to the aggregator.
        Returns a mock gateway reference transaction ID.
        """
        gateway_ref = f"ref_{provider}_{uuid.uuid4().hex[:12]}"
        print(
            f"[MOMO GATEWAY] Push USSD envoyé à {phone_number} ({provider.upper()}) "
            f"pour un montant de {amount} FCFA. Ref: {gateway_ref}"
        )
        return gateway_ref

async def process_payment_success(db: Session, idempotency_key: str, gateway_ref: str, provider_payload: dict | None = None):
    """
    Handles payment confirmation logic.
    Updates transaction and order statuses, and broadcasts the purchase to the live chat.
    """
    # Find transaction
    tx = crud.get_transaction_by_idempotency_key(db, idempotency_key)
    if not tx:
        print(f"[MOMO WEBHOOK] Transaction introuvable pour la clé d'idempotence: {idempotency_key}")
        return False

    if tx.status == "successful":
        # Already processed
        return True

    # Update transaction and order
    crud.update_transaction_status(
        db, 
        transaction_id=tx.id, 
        status="successful", 
        gateway_ref=gateway_ref,
        gateway_response=provider_payload or {"status": "SUCCESS"}
    )
    crud.update_order_status(db, order_id=tx.order_id, status="paid")

    # Fetch product and buyer info for the WebSocket notification
    order = crud.get_order(db, tx.order_id)
    if order:
        product = crud.get_product(db, order.product_id)
        product_name = product.name if product else "un article"
        
        # Broadcast purchase event to the websocket channel of the live
        await manager.broadcast_to_live(
            live_id=order.live_id,
            message={
                "event": "purchase_notification",
                "message": f"Félicitations à {order.delivery_name} qui a acheté {product_name} ! 🎉",
                "product_id": order.product_id,
                "order_id": order.id
            }
        )
        print(f"[MOMO WEBHOOK] Commande {order.id} payée avec succès. Notification WebSocket envoyée.")
        return True
    return False

momo_gateway = MobileMoneyGateway()
