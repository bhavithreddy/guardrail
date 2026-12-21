from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_health():
    assert client.get("/health").json()["status"] == "ok"


def test_retry_does_not_duplicate():
    headers = {"Idempotency-Key": "abc"}
    body = {"item": "book", "quantity": 1}
    first = client.post("/orders", json=body, headers=headers).json()
    second = client.post("/orders", json=body, headers=headers).json()
    assert first["id"] == second["id"]
    assert client.get(f"/orders/{first['id']}").status_code == 200


def test_key_reuse_and_bad_input():
    headers = {"Idempotency-Key": "xyz"}
    client.post("/orders", json={"item": "pen", "quantity": 1}, headers=headers)
    assert client.post("/orders", json={"item": "pen", "quantity": 2}, headers=headers).status_code == 409
    assert client.post("/orders", json={"item": "pen", "quantity": 0}, headers=headers).status_code == 422
