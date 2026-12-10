"""Supabase connector.

Usage:
    from modules.database import get_client, get_user_client

    # Server-side / admin work (bypasses RLS - use with care)
    db = get_client()
    rows = db.table("products").select("*").execute().data

    # Acting on behalf of a logged-in user (RLS policies apply)
    db = get_user_client(access_token)
    rows = db.table("products").select("*").execute().data

Configuration is read from environment variables (or a .env file):
    SUPABASE_URL               e.g. http://127.0.0.1:54321 for local dev
    SUPABASE_ANON_KEY          public anon key
    SUPABASE_SERVICE_ROLE_KEY  secret service-role key (server only!)
"""

import os
from functools import lru_cache

from supabase import Client, create_client

try:
    from dotenv import load_dotenv

    load_dotenv()
except ImportError:  # python-dotenv is optional
    pass


class DatabaseConfigError(RuntimeError):
    """Raised when required Supabase settings are missing."""


# Newer Supabase setups use "publishable"/"secret" key names instead of anon/service-role.
_ENV_FALLBACKS = {
    "SUPABASE_ANON_KEY": "SUPABASE_PUBLISHABLE_KEY",
    "SUPABASE_SERVICE_ROLE_KEY": "SUPABASE_SECRET_KEY",
}


def _require_env(name: str) -> str:
    value = os.getenv(name) or os.getenv(_ENV_FALLBACKS.get(name, ""))
    if not value:
        raise DatabaseConfigError(
            f"Missing environment variable {name}. Add it to your .env file."
        )
    return value


@lru_cache(maxsize=1)
def get_client() -> Client:
    """Shared service-role client. Created once, reused on every call.

    This client bypasses Row Level Security, so only use it for trusted
    server-side operations.
    """
    return create_client(
        _require_env("SUPABASE_URL"),
        _require_env("SUPABASE_SERVICE_ROLE_KEY"),
    )


@lru_cache(maxsize=1)
def get_anon_client() -> Client:
    """Shared anon client, e.g. for sign-in / sign-up calls."""
    return create_client(
        _require_env("SUPABASE_URL"),
        _require_env("SUPABASE_ANON_KEY"),
    )


def new_anon_client() -> Client:
    """Fresh (uncached) anon client.

    Use this for sign-in: signing in stores the session on the client, so a
    shared client would leak one user's session into another request.
    """
    return create_client(
        _require_env("SUPABASE_URL"),
        _require_env("SUPABASE_ANON_KEY"),
    )


def get_user_client(access_token: str) -> Client:
    """New client that queries as the user owning `access_token`.

    RLS policies are enforced, so the user only sees what they're allowed to.
    A fresh client is made per call so tokens never leak between requests.
    """
    client = new_anon_client()
    client.postgrest.auth(access_token)
    return client
