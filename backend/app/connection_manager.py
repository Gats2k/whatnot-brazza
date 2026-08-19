
from fastapi import WebSocket


class ConnectionManager:
    def __init__(self):
        # Maps live_id (int) to list of active WebSockets
        self.active_connections: dict[int, list[WebSocket]] = {}

    async def connect(self, websocket: WebSocket, live_id: int):
        await websocket.accept()
        if live_id not in self.active_connections:
            self.active_connections[live_id] = []
        self.active_connections[live_id].append(websocket)

    def disconnect(self, websocket: WebSocket, live_id: int):
        if live_id in self.active_connections:
            if websocket in self.active_connections[live_id]:
                self.active_connections[live_id].remove(websocket)
            if not self.active_connections[live_id]:
                del self.active_connections[live_id]

    async def send_personal_message(self, message: dict, websocket: WebSocket):
        await websocket.send_json(message)

    async def broadcast_to_live(self, live_id: int, message: dict):
        if live_id in self.active_connections:
            for connection in self.active_connections[live_id]:
                try:
                    await connection.send_json(message)
                except Exception:
                    # Connection might be closed, clean up happens on disconnect
                    pass

manager = ConnectionManager()
