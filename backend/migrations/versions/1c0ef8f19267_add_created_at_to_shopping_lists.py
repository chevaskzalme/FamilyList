
"""add created_at to shopping lists

Revision ID: 1c0ef8f19267
Revises: 4d539b686798
Create Date: 2026-12-03 22:02:31.374437
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = '1c0ef8f19267'
down_revision: Union[str, Sequence[str], None] = '4d539b686798'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # Добавляем новое поле, не удаляя существующие списки.
    op.add_column(
        "shopping_lists",
        sa.Column("created_at", sa.DateTime(), nullable=True)
    )

    # Заполняем дату для всех уже существующих списков.
    op.execute(
        "UPDATE shopping_lists "
        "SET created_at = CURRENT_TIMESTAMP "
        "WHERE created_at IS NULL"
    )


def downgrade() -> None:
    # При откате удаляется только новое поле.
    op.drop_column("shopping_lists", "created_at")
