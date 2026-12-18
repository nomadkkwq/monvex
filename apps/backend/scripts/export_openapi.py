"""Write the API's OpenAPI document to docs/api/openapi.json.

Run from apps/backend:  .venv\\Scripts\\python scripts/export_openapi.py
The web app generates its TypeScript API types from this file (apps/web: npm run gen:api).
"""

import json
import os
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
os.environ.setdefault("MONVEX_DATABASE_URL", "sqlite+aiosqlite:///:memory:")
os.environ.setdefault("MONVEX_JWT_SECRET", "openapi-export-only-not-a-real-secret-000")

from app.main import create_app  # noqa: E402

out = ROOT.parents[1] / "docs" / "api" / "openapi.json"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(json.dumps(create_app().openapi(), indent=2) + "\n", encoding="utf-8")
print(f"wrote {out}")  # noqa: T201
