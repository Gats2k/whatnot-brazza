
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app import crud, models, schemas
from app.database import get_db
from app.routers.auth import get_current_seller

router = APIRouter(prefix="/lives", tags=["Live Streams"])

@router.post("", response_model=schemas.Live)
def create_new_live(
    live_in: schemas.LiveCreate,
    db: Session = Depends(get_db),
    current_seller: models.User = Depends(get_current_seller)
):
    # Check if seller has an active live already, if so, end it first to prevent orphans
    active_lives = db.query(models.Live).filter(
        models.Live.seller_id == current_seller.id,
        models.Live.is_active == True
    ).all()
    for active_live in active_lives:
        crud.end_live(db, active_live.id)

    return crud.create_live(db=db, live=live_in, seller_id=current_seller.id)


@router.get("", response_model=list[schemas.Live])
def read_active_lives(db: Session = Depends(get_db)):
    return crud.get_active_lives(db)


@router.get("/{live_id}", response_model=schemas.LiveDetail)
def read_live_detail(live_id: int, db: Session = Depends(get_db)):
    db_live = crud.get_live(db, live_id)
    if not db_live:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Le live demandé n'existe pas."
        )
    return db_live


@router.post("/{live_id}/end", response_model=schemas.Live)
def close_live(
    live_id: int,
    db: Session = Depends(get_db),
    current_seller: models.User = Depends(get_current_seller)
):
    db_live = crud.get_live(db, live_id)
    if not db_live:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Le live demandé n'existe pas."
        )
    
    if db_live.seller_id != current_seller.id and current_seller.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Vous n'êtes pas autorisé à fermer ce live."
        )
        
    return crud.end_live(db, live_id)
