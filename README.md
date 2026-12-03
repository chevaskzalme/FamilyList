\# FamilyList — Семейный список покупок



\## Описание проекта



FamilyList — мобильное Android-приложение для создания и управления семейными списками покупок.



Проект разработан в рамках индивидуального задания по дисциплине «Мобильные технологии».



\## Используемые технологии



\- \*\*Мобильное приложение:\*\* Flutter, Dart.

\- \*\*Серверная часть:\*\* Python, FastAPI.

\- \*\*База данных:\*\* SQLite.

\- \*\*Работа с API:\*\* HTTP, REST.

\- \*\*Локальное хранение:\*\* SQLite (sqflite).

\- \*\*Миграции базы данных:\*\* Alembic.

\- \*\*Авторизация:\*\* JWT, хеширование паролей.



\## Возможности приложения



\- Авторизация пользователей.

\- Просмотр списков покупок.

\- Создание, редактирование и удаление списков.

\- Добавление и редактирование товаров.

\- Отметка купленных товаров.

\- Удаление товаров.

\- Передача списка через системное меню Android.

\- Локальное хранение снимков данных.



\## Структура проекта



\- `backend/` — серверная часть FastAPI.

\- `backend/migrations/` — миграции базы данных.

\- `backend/tests/` — тесты API.

\- `mobile/` — Flutter-приложение.

\- `mobile/lib/` — исходный код мобильного приложения.



\## Запуск Backend



Перейти в папку backend:



```powershell

cd backend

```



Создать и активировать виртуальное окружение при необходимости:



```powershell

python -m venv .venv

.\\.venv\\Scripts\\Activate.ps1

```



Установить зависимости:



```powershell

pip install fastapi "uvicorn\[standard]" sqlalchemy alembic "pwdlib\[argon2]" "python-jose\[cryptography]"

```



Задать секретный ключ для локального запуска:



```powershell

$env:SECRET\_KEY = \[Convert]::ToBase64String(\[Security.Cryptography.RandomNumberGenerator]::GetBytes(32))

```



Запустить сервер:



```powershell

python -m uvicorn main:app --reload

```



Документация API:



http://127.0.0.1:8000/docs



\## Запуск мобильного приложения



Открыть второе окно терминала и перейти в папку:



```powershell

cd mobile

```



Установить зависимости:



```powershell

flutter pub get

```



Запустить приложение на Android-эмуляторе:



```powershell

flutter run

```



Для подключения Android-эмулятора к локальному серверу используется адрес:



`http://10.0.2.2:8000`



\## Тестовые аккаунты



Для демонстрации предусмотрены две тестовые учётные записи:



\- `user1`

\- `user2`



Пароль для демонстрационных аккаунтов: `123456`.



\## Проверка проекта



Тесты Backend:



```powershell

cd backend

python -m pytest

```



Тесты Flutter:



```powershell

cd mobile

flutter test

```



\## GitHub



Исходный код проекта:



https://github.com/chevaskzalme/FamilyList



