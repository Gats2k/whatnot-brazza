import datetime

from fastapi import APIRouter, WebSocket, WebSocketDisconnect

from app.connection_manager import manager

router = APIRouter(tags=["WebSockets"])

@router.websocket("/lives/{live_id}/ws")
async def websocket_endpoint(websocket: WebSocket, live_id: int):
    # Register the connection
    await manager.connect(websocket, live_id)
    
    # Broadcast join message or log
    print(f"[WEBSOCKET] Client connecté au live {live_id}")
    
    try:
        while True:
            # Wait for messages from this client
            data = await websocket.receive_json()
            
            # Expecting messages formatted like:
            # {"type": "chat", "user_name": "...", "content": "..."}
            msg_type = data.get("type")
            
            if msg_type == "chat":
                user_name = data.get("user_name", "Anonyme")
                content = data.get("content", "")
                
                # Broadcast back to all clients in the live
                await manager.broadcast_to_live(
                    live_id=live_id,
                    message={
                        "event": "chat_message",
                        "user_name": user_name,
                        "content": content,
                        "timestamp": datetime.datetime.utcnow().isoformat()
                    }
                )
                
    except WebSocketDisconnect:
        manager.disconnect(websocket, live_id)
        print(f"[WEBSOCKET] Client déconnecté du live {live_id}")
    except Exception as e:
        manager.disconnect(websocket, live_id)
        print(f"[WEBSOCKET ERROR] Erreur sur la connexion du live {live_id}: {e}")
