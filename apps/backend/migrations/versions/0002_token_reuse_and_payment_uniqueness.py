"""remember every used refresh token; one transaction settles one payment request; indexes for request lists

Upgrading stops if two requests were already settled with the same transaction. That would be the very problem this
constraint prevents, so look at those rows instead of deleting one.

Revision ID: 0002
Revises: 0001
Create Date: 2026-12-22
"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0002"
down_revision: str | None = "0001"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

ACTIVE = sa.text("status in ('open','pending_verification')")


def upgrade() -> None:
    op.create_table(
        "used_refresh_tokens",
        sa.Column("token_hash", sa.String(64), primary_key=True),
        sa.Column(
            "session_id", sa.Uuid(), sa.ForeignKey("auth_sessions.id", ondelete="CASCADE"), nullable=False
        ),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index("ix_used_refresh_tokens_session_id", "used_refresh_tokens", ["session_id"])
    op.execute(
        "insert into used_refresh_tokens (token_hash, session_id, created_at) "
        "select previous_refresh_token_hash, id, created_at from auth_sessions "
        "where previous_refresh_token_hash is not null"
    )
    with op.batch_alter_table("auth_sessions") as batch:
        batch.drop_index("ix_auth_sessions_previous_refresh_token_hash")
        batch.drop_column("previous_refresh_token_hash")

    with op.batch_alter_table("payment_requests") as batch:
        batch.create_unique_constraint("uq_payment_requests_paid_tx", ["network_id", "paid_tx_hash"])
        batch.drop_index("ix_payment_requests_user_id")
    op.create_index(
        "ix_payment_requests_user_mode_created", "payment_requests", ["user_id", "mode", "created_at", "id"]
    )
    op.create_index(
        "ix_payment_requests_active",
        "payment_requests",
        ["status", "updated_at"],
        postgresql_where=ACTIVE,
        sqlite_where=ACTIVE,
    )


def downgrade() -> None:
    op.drop_index("ix_payment_requests_active", "payment_requests")
    op.drop_index("ix_payment_requests_user_mode_created", "payment_requests")
    with op.batch_alter_table("payment_requests") as batch:
        batch.create_index("ix_payment_requests_user_id", ["user_id"])
        batch.drop_constraint("uq_payment_requests_paid_tx", type_="unique")
    with op.batch_alter_table("auth_sessions") as batch:
        batch.add_column(sa.Column("previous_refresh_token_hash", sa.String(64), nullable=True))
        batch.create_index("ix_auth_sessions_previous_refresh_token_hash", ["previous_refresh_token_hash"])
    op.drop_table("used_refresh_tokens")
