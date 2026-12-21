import os
from uuid import uuid4

from fastapi import FastAPI, Header, HTTPException
from pydantic import BaseModel, Field

app = FastAPI(title="Orders API")

# In memory for now: data is lost on restart. A database comes later.
orders: dict[str, dict] = {}
keys: dict[str, str] = {}


class OrderIn(BaseModel):
    item: str = Field(min_length=1, max_length=100)
    quantity: int = Field(gt=0, le=1000)


@app.get("/health")
def health():
    return {"status": "ok", "region": os.getenv("APP_REGION", "local")}


@app.post("/orders", status_code=201)
def create_order(order: OrderIn, idempotency_key: str = Header(min_length=1)):
    # Same key returns the same order, so a retry never creates a duplicate.
    if idempotency_key in keys:
        saved = orders[keys[idempotency_key]]
        if {k: saved[k] for k in ("item", "quantity")} != order.model_dump():
            raise HTTPException(409, "Key already used for a different order")
        return saved
    order_id = str(uuid4())
    orders[order_id] = {"id": order_id, **order.model_dump()}
    keys[idempotency_key] = order_id
    return orders[order_id]


@app.get("/orders/{order_id}")
def get_order(order_id: str):
    if order_id not in orders:
        raise HTTPException(404, "Order not found")
    return orders[order_id]
