
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app import crud, models, schemas
from app.connection_manager import manager
from app.database import get_db
from app.routers.auth import get_current_seller

router = APIRouter(tags=["Products"])

@router.post("/lives/{live_id}/products", response_model=schemas.Product)
def add_product_to_live(
    live_id: int,
    product_in: schemas.ProductCreate,
    db: Session = Depends(get_db),
    current_seller: models.User = Depends(get_current_seller)
):
    db_live = crud.get_live(db, live_id)
    if not db_live:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Le live spécifié n'existe pas."
        )
    
    if db_live.seller_id != current_seller.id and current_seller.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Vous n'êtes pas le vendeur propriétaire de ce live."
        )
        
    return crud.create_product(db=db, product=product_in, live_id=live_id)


@router.get("/lives/{live_id}/products", response_model=list[schemas.Product])
def read_live_products(live_id: int, db: Session = Depends(get_db)):
    db_live = crud.get_live(db, live_id)
    if not db_live:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Le live spécifié n'existe pas."
        )
    return crud.get_live_products(db, live_id)


@router.post("/products/{product_id}/pin", response_model=schemas.Product)
async def pin_product_in_live(
    product_id: int,
    db: Session = Depends(get_db),
    current_seller: models.User = Depends(get_current_seller)
):
    db_product = crud.get_product(db, product_id)
    if not db_product:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Produit introuvable."
        )
        
    db_live = crud.get_live(db, db_product.live_id)
    if db_live.seller_id != current_seller.id and current_seller.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Vous n'avez pas l'autorisation d'épingler des produits pour ce live."
        )
        
    updated_product = crud.pin_product(db, product_id, db_live.id)
    
    # Broadcast pin event to all websocket connections in the live
    await manager.broadcast_to_live(
        live_id=db_live.id,
        message={
            "event": "product_pinned",
            "product": {
                "id": updated_product.id,
                "live_id": updated_product.live_id,
                "name": updated_product.name,
                "description": updated_product.description,
                "price": updated_product.price,
                "stock": updated_product.stock,
                "image_url": updated_product.image_url,
                "is_pinned": updated_product.is_pinned
            }
        }
    )
    
    return updated_product


@router.post("/products/{product_id}/unpin", response_model=schemas.Product)
async def unpin_product_in_live(
    product_id: int,
    db: Session = Depends(get_db),
    current_seller: models.User = Depends(get_current_seller)
):
    db_product = crud.get_product(db, product_id)
    if not db_product:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Produit introuvable."
        )
        
    db_live = crud.get_live(db, db_product.live_id)
    if db_live.seller_id != current_seller.id and current_seller.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Vous n'avez pas l'autorisation de désépingler ce produit."
        )
        
    updated_product = crud.unpin_product(db, product_id)
    
    # Broadcast unpin event to all websocket connections in the live
    await manager.broadcast_to_live(
        live_id=db_live.id,
        message={
            "event": "product_unpinned",
            "product_id": updated_product.id
        }
    )
    
    return updated_product
