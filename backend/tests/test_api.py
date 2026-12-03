
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

import models
from database import Base
from main import app, get_db
from auth import hash_password


@pytest.fixture
def client():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )

    TestingSessionLocal = sessionmaker(
        autocommit=False,
        autoflush=False,
        bind=engine,
    )

    Base.metadata.create_all(bind=engine)

    db = TestingSessionLocal()
    db.add_all([
        models.User(username="user1", password=hash_password("123456")),
        models.User(username="user2", password=hash_password("123456")),
    ])
    db.commit()
    db.close()

    def override_get_db():
        db = TestingSessionLocal()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = override_get_db

    with TestClient(app) as test_client:
        yield test_client

    app.dependency_overrides.clear()
    Base.metadata.drop_all(bind=engine)
    engine.dispose()


def login(client, username):
    response = client.post(
        "/login",
        json={"username": username, "password": "123456"},
    )
    assert response.status_code == 200
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def test_login(client):
    response = client.post(
        "/login",
        json={"username": "user1", "password": "123456"},
    )
    assert response.status_code == 200
    assert "access_token" in response.json()


def test_create_list_and_product(client):
    headers = login(client, "user1")

    list_response = client.post(
        "/lists",
        json={"title": "Тестовый список"},
        headers=headers,
    )
    assert list_response.status_code == 200

    list_id = list_response.json()["id"]

    product_response = client.post(
        f"/lists/{list_id}/products",
        json={"name": "Молоко", "quantity": "2 упаковки"},
        headers=headers,
    )
    assert product_response.status_code == 200

    products_response = client.get(
        f"/lists/{list_id}/products",
        headers=headers,
    )
    assert products_response.status_code == 200
    assert products_response.json()[0]["name"] == "Молоко"


def test_mark_product_as_purchased(client):
    headers = login(client, "user1")

    list_response = client.post(
        "/lists",
        json={"title": "Список покупок"},
        headers=headers,
    )
    list_id = list_response.json()["id"]

    product_response = client.post(
        f"/lists/{list_id}/products",
        json={"name": "Хлеб", "quantity": "1"},
        headers=headers,
    )
    product_id = product_response.json()["id"]

    update_response = client.put(
        f"/products/{product_id}",
        json={
            "name": "Хлеб",
            "quantity": "1",
            "purchased": True,
        },
        headers=headers,
    )

    assert update_response.status_code == 200

    products_response = client.get(
        f"/lists/{list_id}/products",
        headers=headers,
    )

    assert products_response.status_code == 200
    assert products_response.json()[0]["purchased"] is True


def test_account_isolation(client):
    user1_headers = login(client, "user1")
    user2_headers = login(client, "user2")

    client.post(
        "/lists",
        json={"title": "Личный список user1"},
        headers=user1_headers,
    )

    response = client.get("/lists", headers=user2_headers)

    assert response.status_code == 200
    assert response.json()["total"] == 0
    assert response.json()["items"] == []
