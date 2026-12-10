from datetime import date, datetime, timezone

from fastapi import Depends, FastAPI, HTTPException
from pydantic import BaseModel

from modules.auth import get_current_user, get_profile
from modules.log import log
from modules.database import get_client, new_anon_client

app = FastAPI()

BASE_ENDPOINT = "/api/"


class LoginRequest(BaseModel):
    email: str
    password: str

def update_last_activity(profile_id: int):
    try:
        get_client().table("users").update(
            {"last_activity": datetime.now(timezone.utc).isoformat()}
        ).eq("id", profile_id).execute()
    except Exception as error:
        log(f"Could not update last_activity for user {profile_id}: {error}", "WARNING")


@app.post("/login")
def login(credentials: LoginRequest):
    email = credentials.email.strip().lower()
    if not email or not credentials.password:
        raise HTTPException(status_code=400, detail="Email and password are required")

    # 1. Check the password against Supabase Auth (auth.users).
    try:
        auth_response = new_anon_client().auth.sign_in_with_password(
            {"email": email, "password": credentials.password}
        )
    except Exception as error:
        log(f"Failed login for {email}: {error}", "WARNING")
        raise HTTPException(status_code=401, detail="Invalid email or password")

    session = auth_response.session
    auth_user = auth_response.user
    if session is None or auth_user is None:
        raise HTTPException(status_code=401, detail="Invalid email or password")

    # 2. Load the matching profile from public.users (linked via auth_id).
    try:
        profile = get_profile(auth_user.id)
    except Exception as error:
        log(f"Error loading profile for auth user {auth_user.id}: {error}", "ERROR")
        raise HTTPException(status_code=500, detail="There has been an error")

    if profile is None:
        log(f"Auth user {auth_user.id} has no public.users row", "WARNING")
        raise HTTPException(status_code=403, detail="No user profile linked to this account")

    # 3. Track activity. Done with the service client because authenticated
    #    users aren't allowed to update last_activity themselves.
    try:
        get_client().table("users").update(
            {"last_activity": datetime.now(timezone.utc).isoformat()}
        ).eq("id", profile["id"]).execute()
    except Exception as error:
        log(f"Could not update last_activity for user {profile['id']}: {error}", "WARNING")

    update_last_activity(profile["id"])
    log(f"User {profile['id']} logged in", "INFO")

    return {
        "access_token": session.access_token,
        "refresh_token": session.refresh_token,
        "expires_at": session.expires_at,
        "token_type": "bearer",
        "user": profile,
    }


def group_food_by_type(rows: list[dict]) -> list[dict]:
    """Sum amounts per food type; next_date is the earliest date from today onward."""
    today = date.today().isoformat()
    groups: dict[int, dict] = {}

    for row in rows:
        food_type = row.get("food_types") or {}
        group = groups.setdefault(row["food_type_id"], {
            "food_type_id": row["food_type_id"],
            "name": food_type.get("name"),
            "label": food_type.get("label"),
            "weight_type": food_type.get("weight_type"),
            "amount": 0,
            "items": 0,
            "next_date": None,
        })
        group["amount"] += row["amount"] or 0
        group["items"] += 1

        row_date = row.get("next_date")
        if row_date and row_date >= today and (group["next_date"] is None or row_date < group["next_date"]):
            group["next_date"] = row_date

    return sorted(groups.values(), key=lambda g: (g["next_date"] is None, g["next_date"] or ""))


@app.get("/me")
def me(user: dict = Depends(get_current_user)):
    return user


@app.get("/food")
def index(grouped: bool = False, user: dict = Depends(get_current_user)):
    columns = "*, food_types(name, label, weight_type)" if grouped else "*"
    try:
        response = get_client().table('food').select(columns).execute()
    except Exception as error:
        log(f"Error loading food: {error}", "ERROR")
        return f'There has been an error'

    if not response.data:
        return f'No food found'

    if grouped:
        return group_food_by_type(response.data)

    return response.data

@app.get("/food/{food_name}")
def get_food(food_name: str, user: dict = Depends(get_current_user)):
    food_name = food_name.strip().lower()
    if not food_name:
        return f'Invalid food name'

    try:
        type_response = get_client().table('food_types').select("*").eq("name", food_name).execute()
        if not type_response.data:
            return f'Food type not found'
        food_type = type_response.data[0]

        response = (
            get_client().table('food')
            .select("*")
            .eq("food_type_id", food_type["id"])
            .order("next_date")
            .execute()
        )
    except Exception as error:
        log(f"Error loading food item: {error}", "ERROR")
        return f'There has been an error'

    rows = [{**row, "food_types": food_type} for row in response.data]
    summary = group_food_by_type(rows)[0] if rows else {
        "food_type_id": food_type["id"],
        "name": food_type["name"],
        "label": food_type["label"],
        "weight_type": food_type["weight_type"],
        "amount": 0,
        "items": 0,
        "next_date": None,
    }

    return {**summary, "rows": response.data}


if __name__ == '__main__':
    import uvicorn

    uvicorn.run("api:app", reload=True)
