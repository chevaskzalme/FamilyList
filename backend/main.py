
from fastapi import FastAPI, Depends, HTTPException
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from pydantic import BaseModel
from sqlalchemy.orm import Session
from jose import jwt, JWTError

from database import engine, Base, SessionLocal
import models
from auth import hash_password, verify_password, create_access_token
from auth import SECRET_KEY, ALGORITHM

Base.metadata.create_all(bind=engine)

app = FastAPI(
    title="FamilyList API",
    description="API семейного списка покупок",
    version="1.0.0"
)

security = HTTPBearer()


# Получение соединения с базой данных
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


# Модели запросов
class LoginData(BaseModel):
    username: str
    password: str


class ListData(BaseModel):
    title: str


class ProductData(BaseModel):
    name: str
    quantity: str = "1"


class ProductUpdate(BaseModel):
    name: str
    quantity: str
    purchased: bool


# Создание демонстрационных аккаунтов, списков и товаров
@app.on_event("startup")
def create_demo_users():
    db = SessionLocal()

    demo_users = [
        ("user1", "123456"),
        ("user2", "123456")
    ]

    demo_lists = [
        (
            "Демо: Продукты на неделю",
            [
                ("Молоко", "2 упаковки"),
                ("Хлеб", "1 шт."),
                ("Яйца", "10 шт.")
            ]
        ),
        (
            "Демо: Завтрак",
            [
                ("Овсянка", "1 упаковка"),
                ("Бананы", "5 шт."),
                ("Йогурт", "2 шт.")
            ]
        ),
        (
            "Демо: Для дома",
            [
                ("Средство для посуды", "1 шт."),
                ("Губки", "1 упаковка"),
                ("Мусорные пакеты", "1 рулон")
            ]
        )
    ]

    try:
        for username, password in demo_users:
            user = db.query(models.User).filter_by(
                username=username
            ).first()

            if not user:
                user = models.User(
                    username=username,
                    password=hash_password(password)
                )
                db.add(user)
                db.commit()
                db.refresh(user)

            for list_title, products in demo_lists:
                shopping_list = db.query(
                    models.ShoppingList
                ).filter_by(
                    user_id=user.id,
                    title=list_title
                ).first()

                if not shopping_list:
                    shopping_list = models.ShoppingList(
                        title=list_title,
                        user_id=user.id
                    )
                    db.add(shopping_list)
                    db.commit()
                    db.refresh(shopping_list)

                for product_name, quantity in products:
                    existing_product = db.query(
                        models.Product
                    ).filter_by(
                        list_id=shopping_list.id,
                        name=product_name
                    ).first()

                    if not existing_product:
                        db.add(models.Product(
                            name=product_name,
                            quantity=quantity,
                            purchased=False,
                            list_id=shopping_list.id
                        ))

                db.commit()
    finally:
        db.close()


# Проверка авторизации
def get_current_user(
    credentials: HTTPAuthorizationCredentials = Depends(security),
    db: Session = Depends(get_db)
):
    token = credentials.credentials

    revoked = db.query(models.RevokedToken).filter_by(
        token=token
    ).first()

    if revoked:
        raise HTTPException(status_code=401, detail="Вы вышли из аккаунта")

    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        username = payload.get("sub")

        if not username:
            raise HTTPException(status_code=401, detail="Недействительный токен")

    except JWTError:
        raise HTTPException(status_code=401, detail="Недействительный токен")

    user = db.query(models.User).filter_by(username=username).first()

    if not user:
        raise HTTPException(status_code=401, detail="Пользователь не найден")

    return user


@app.get("/")
def home():
    return {"message": "FamilyList API работает!"}


# Вход
@app.post("/login")
def login(data: LoginData, db: Session = Depends(get_db)):
    user = db.query(models.User).filter_by(
        username=data.username
    ).first()

    if not user or not verify_password(data.password, user.password):
        raise HTTPException(
            status_code=401,
            detail="Неверный логин или пароль"
        )

    token = create_access_token(user.username)

    return {
        "access_token": token,
        "token_type": "bearer",
        "username": user.username
    }


# Выход
@app.post("/logout")
def logout(
    credentials: HTTPAuthorizationCredentials = Depends(security),
    db: Session = Depends(get_db)
):
    token = credentials.credentials

    exists = db.query(models.RevokedToken).filter_by(
        token=token
    ).first()

    if not exists:
        db.add(models.RevokedToken(token=token))
        db.commit()

    return {"message": "Вы вышли из аккаунта"}


# Получение списков с поиском и пагинацией
@app.get("/lists")
def get_lists(
    search: str = "",
    skip: int = 0,
    limit: int = 10,
    db: Session = Depends(get_db),
    user: models.User = Depends(get_current_user)
):
    query = db.query(models.ShoppingList).filter_by(
        user_id=user.id
    )

    if search:
        query = query.filter(
            models.ShoppingList.title.ilike(f"%{search}%")
        )

    total = query.count()
    items = query.offset(skip).limit(limit).all()

    return {
        "total": total,
        "items": [
            {"id": item.id, "title": item.title}
            for item in items
        ]
    }


# Создание списка
@app.post("/lists")
def create_list(
    data: ListData,
    db: Session = Depends(get_db),
    user: models.User = Depends(get_current_user)
):
    item = models.ShoppingList(
        title=data.title,
        user_id=user.id
    )

    db.add(item)
    db.commit()
    db.refresh(item)

    return {"id": item.id, "title": item.title}


# Изменение списка
@app.put("/lists/{list_id}")
def update_list(
    list_id: int,
    data: ListData,
    db: Session = Depends(get_db),
    user: models.User = Depends(get_current_user)
):
    item = db.query(models.ShoppingList).filter_by(
        id=list_id,
        user_id=user.id
    ).first()

    if not item:
        raise HTTPException(status_code=404, detail="Список не найден")

    item.title = data.title
    db.commit()

    return {"message": "Список обновлён"}


# Удаление списка
@app.delete("/lists/{list_id}")
def delete_list(
    list_id: int,
    db: Session = Depends(get_db),
    user: models.User = Depends(get_current_user)
):
    item = db.query(models.ShoppingList).filter_by(
        id=list_id,
        user_id=user.id
    ).first()

    if not item:
        raise HTTPException(status_code=404, detail="Список не найден")

    db.delete(item)
    db.commit()

    return {"message": "Список удалён"}


# Просмотр товаров списка
@app.get("/lists/{list_id}/products")
def get_products(
    list_id: int,
    db: Session = Depends(get_db),
    user: models.User = Depends(get_current_user)
):
    item = db.query(models.ShoppingList).filter_by(
        id=list_id,
        user_id=user.id
    ).first()

    if not item:
        raise HTTPException(status_code=404, detail="Список не найден")

    return [
        {
            "id": product.id,
            "name": product.name,
            "quantity": product.quantity,
            "purchased": product.purchased
        }
        for product in item.products
    ]


# Добавление товара
@app.post("/lists/{list_id}/products")
def create_product(
    list_id: int,
    data: ProductData,
    db: Session = Depends(get_db),
    user: models.User = Depends(get_current_user)
):
    item = db.query(models.ShoppingList).filter_by(
        id=list_id,
        user_id=user.id
    ).first()

    if not item:
        raise HTTPException(status_code=404, detail="Список не найден")

    product = models.Product(
        name=data.name,
        quantity=data.quantity,
        list_id=list_id
    )

    db.add(product)
    db.commit()
    db.refresh(product)

    return {"id": product.id, "name": product.name}


# Изменение товара
@app.put("/products/{product_id}")
def update_product(
    product_id: int,
    data: ProductUpdate,
    db: Session = Depends(get_db),
    user: models.User = Depends(get_current_user)
):
    product = db.query(models.Product).join(
        models.ShoppingList
    ).filter(
        models.Product.id == product_id,
        models.ShoppingList.user_id == user.id
    ).first()

    if not product:
        raise HTTPException(status_code=404, detail="Товар не найден")

    product.name = data.name
    product.quantity = data.quantity
    product.purchased = data.purchased

    db.commit()

    return {"message": "Товар обновлён"}


# Удаление товара
@app.delete("/products/{product_id}")
def delete_product(
    product_id: int,
    db: Session = Depends(get_db),
    user: models.User = Depends(get_current_user)
):
    product = db.query(models.Product).join(
        models.ShoppingList
    ).filter(
        models.Product.id == product_id,
        models.ShoppingList.user_id == user.id
    ).first()

    if not product:
        raise HTTPException(status_code=404, detail="Товар не найден")

    db.delete(product)
    db.commit()

    return {"message": "Товар удалён"}
