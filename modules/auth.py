"""

auth.py

We hebben hier algemene functies voor authenticatie:
- Wachtwoord vergelijken
- Token genereren
- Token valideren

"""

import hashlib
import hmac
import secrets
from typing import Optional

from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from modules.database import get_client
from modules.log import log

ITERATIONS = 200_000

def hash_password(password: str) -> str:
    salt = secrets.token_bytes(16)   # random per user, so equal passwords get different hashes
    digest = hashlib.pbkdf2_hmac("sha256", password.encode(), salt, ITERATIONS)
    return f"{salt.hex()}${digest.hex()}"


def check_password(password: str, stored: str) -> bool:
    try:
        salt_hex, digest_hex = stored.split("$")
    except ValueError:
        return False
    digest = hashlib.pbkdf2_hmac("sha256", password.encode(), bytes.fromhex(salt_hex), ITERATIONS)
    return hmac.compare_digest(digest.hex(), digest_hex)   # compare_digest: no timing leaks


def new_token() -> str:
    return secrets.token_urlsafe(32)


def hash_token(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()

# ---------------------------------------------------------------------------
# Supabase Auth + public.users
# ---------------------------------------------------------------------------

PROFILE_COLUMNS = "id, auth_id, first_name, last_name, mail_address, address, role_id, roles(name, label)"

_bearer = HTTPBearer(auto_error=False)


def get_profile(auth_id: str) -> Optional[dict]:
    """The public.users row linked to a Supabase Auth user, or None."""
    response = (
        get_client().table("users")
        .select(PROFILE_COLUMNS)
        .eq("auth_id", auth_id)
        .limit(1)
        .execute()
    )
    return response.data[0] if response.data else None


def get_current_user(credentials: Optional[HTTPAuthorizationCredentials] = Depends(_bearer)) -> dict:
    """FastAPI dependency: validates the bearer token and returns the user's profile.

    Usage:
        @app.get("/something")
        def something(user: dict = Depends(get_current_user)):
            ...
    """
    if credentials is None:
        raise HTTPException(
            status_code=401,
            detail="Not logged in",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # Let Supabase Auth check the token (signature, expiry, revoked sessions).
    try:
        auth_response = get_client().auth.get_user(credentials.credentials)
    except Exception as error:
        log(f"Invalid token: {error}", "WARNING")
        auth_response = None

    if auth_response is None or auth_response.user is None:
        raise HTTPException(
            status_code=401,
            detail="Invalid or expired token",
            headers={"WWW-Authenticate": "Bearer"},
        )

    try:
        profile = get_profile(auth_response.user.id)
    except Exception as error:
        log(f"Error loading profile for auth user {auth_response.user.id}: {error}", "ERROR")
        raise HTTPException(status_code=500, detail="There has been an error")

    if profile is None:
        raise HTTPException(status_code=403, detail="No user profile linked to this account")

    return profile
