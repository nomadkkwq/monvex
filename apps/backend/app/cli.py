"""Operational commands.

``python -m app.cli create-admin admin@example.com`` — creates (or promotes) an administrator. The password is read
from an interactive prompt, or from ``MONVEX_ADMIN_PASSWORD`` for automation; it is never accepted as an argument so it
does not end up in shell history.
"""

from __future__ import annotations

import argparse
import asyncio
import getpass
import os
import sys

from sqlalchemy import select

from app.core.config import get_settings
from app.core.security import hash_password
from app.db.models import NotificationPreference, User, UserRole
from app.db.session import dispose_engine, init_engine, session_factory


async def create_admin(email: str, password: str) -> str:
    init_engine(get_settings())
    try:
        async with session_factory()() as db:
            user = await db.scalar(select(User).where(User.email == email.lower()))
            if user is None:
                user = User(email=email.lower(), password_hash=hash_password(password), role=UserRole.ADMIN)
                db.add(user)
                await db.flush()
                db.add(NotificationPreference(user_id=user.id))
                result = "created"
            else:
                user.role = UserRole.ADMIN
                result = "promoted"
            await db.commit()
            return result
    finally:
        await dispose_engine()


def main() -> None:
    parser = argparse.ArgumentParser(prog="python -m app.cli")
    sub = parser.add_subparsers(dest="command", required=True)
    admin = sub.add_parser("create-admin")
    admin.add_argument("email")
    args = parser.parse_args()
    if args.command == "create-admin":
        password = os.environ.get("MONVEX_ADMIN_PASSWORD") or getpass.getpass("Admin password (min 12 chars): ")
        if len(password) < 12:
            sys.exit("password too short")
        print(asyncio.run(create_admin(args.email, password)))  # noqa: T201


if __name__ == "__main__":
    main()
