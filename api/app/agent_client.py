"""Call the PRIVATE agent service. On Cloud Run we attach a Google-signed ID token for the
agent's URL; Cloud Run checks it and that api-sa has the Invoker role. Locally: no token."""
import asyncio
import os

import google.auth.transport.requests
import google.oauth2.id_token
import httpx

AGENT_URL = os.getenv("AGENT_URL", "http://localhost:8081").rstrip("/")

def _id_token() -> str | None:
    if not os.getenv("K_SERVICE"):          # K_SERVICE is set only when running on Cloud Run
        return None
    req = google.auth.transport.requests.Request()
    return google.oauth2.id_token.fetch_id_token(req, AGENT_URL)   # audience = agent URL

async def ask_agent(payload: dict, user_token: str | None) -> dict:
    headers = {}
    token = await asyncio.to_thread(_id_token)
    if token:
        headers["Authorization"] = f"Bearer {token}"      # proves "I am api-sa" to Cloud Run
    if user_token:
        headers["X-User-Token"] = user_token              # the end user's JWT, for the agent's tools
    # 100 s: below Cloud Run's 120 s request timeout, so the browser always gets a JSON answer
    async with httpx.AsyncClient(timeout=100) as client:
        r = await client.post(f"{AGENT_URL}/chat", json=payload, headers=headers)
        if r.status_code >= 400:
            raise RuntimeError(f"agent HTTP {r.status_code}: {r.text[:300]}")
        return r.json()
