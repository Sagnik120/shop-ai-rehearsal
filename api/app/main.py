"""api service: orders, inventory, products, auth ... plus a gateway to the private agent."""
import os

from fastapi import FastAPI, Header, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

from . import db
from .agent_client import ask_agent

app = FastAPI(title="shop api")

origins = [o.strip() for o in os.getenv("CORS_ORIGINS", "http://localhost:5173").split(",") if o.strip()]
app.add_middleware(CORSMiddleware, allow_origins=origins, allow_credentials=True,
                   allow_methods=["*"], allow_headers=["*"])

@app.get("/health")
@app.get("/api/health")
def health():                       # cheap: no DB, no LLM (used by Cloud Run and the LB)
    return {"status": "ok"}

@app.get("/api/health/db")
def health_db():                    # call this just before the demo to wake Neon up
    try:
        return {"db": "ok" if db.ping() else "not configured"}
    except Exception as e:          # show the reason (never the password) instead of a bare 500
        msg = str(e).splitlines()[0][:160] if isinstance(e, RuntimeError) else type(e).__name__
        raise HTTPException(503, f"db error: {msg}")

@app.get("/api/v1/version")
def version():                      # shows WHICH deployment answered: great for phase demos
    return {"service": os.getenv("K_SERVICE", "local"),
            "revision": os.getenv("K_REVISION", "local"),
            "commit": os.getenv("GIT_SHA", "dev")}

class ChatIn(BaseModel):
    thread_id: str
    message: str

@app.post("/api/v1/assistant/chat")
async def assistant_chat(body: ChatIn, authorization: str | None = Header(default=None)):
    try:
        return await ask_agent(body.model_dump(), authorization)
    except RuntimeError as e:          # the agent answered with an error: pass its reason on
        raise HTTPException(502, str(e))
    except Exception as e:
        raise HTTPException(502, f"agent unavailable: {type(e).__name__}")

# Add your routers here, e.g.  from .orders import router as orders ; app.include_router(orders)
