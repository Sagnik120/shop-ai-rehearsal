"""agent service (PRIVATE on Cloud Run: only api-sa may call it; Cloud Run checks the token)."""
import logging
import os
from contextlib import asynccontextmanager

from fastapi import FastAPI, Header, HTTPException
from fastapi.concurrency import run_in_threadpool
from pydantic import BaseModel

from . import memory
from .graph import build_graph, make_llm

log = logging.getLogger("agent")
state = {"graph": None, "error": None}

@asynccontextmanager
async def lifespan(app: FastAPI):
    # Never crash at start-up: a missing key or bad DB is reported by /health and /chat instead
    try:
        state["graph"] = build_graph(make_llm(), memory.make_checkpointer())
    except Exception as e:
        state["error"] = f"{type(e).__name__}: {str(e).splitlines()[0][:160] if str(e) else ''}"
        log.error("Agent not ready: %s", state["error"])
    yield
    memory.close()

app = FastAPI(title="shop agent", lifespan=lifespan)

@app.get("/health")
def health():
    return {"status": "ok", "ready": state["graph"] is not None, "memory": memory.MODE,
            "error": state["error"]}

@app.get("/version")
def version():
    return {"service": os.getenv("K_SERVICE", "local"), "revision": os.getenv("K_REVISION", "local"),
            "commit": os.getenv("GIT_SHA", "dev")}

class ChatIn(BaseModel):
    thread_id: str
    message: str

@app.post("/chat")
async def chat(body: ChatIn, x_user_token: str | None = Header(default=None)):
    # x_user_token = the end user's JWT, forwarded by the api. Pass it to tools that call the api,
    # so the agent can only do what this user is allowed to do.
    if state["graph"] is None:
        raise HTTPException(503, f"agent not ready: {state['error']}")
    config = {"configurable": {"thread_id": body.thread_id, "user_token": x_user_token}}
    try:
        out = await run_in_threadpool(state["graph"].invoke,
                                      {"messages": [("user", body.message)]}, config)
    except Exception as e:   # e.g. wrong model name, quota, bad key: say so clearly
        msg = f"{type(e).__name__}: {str(e).splitlines()[0][:200] if str(e) else ''}"
        log.error("LLM call failed: %s", msg)
        raise HTTPException(502, f"LLM error ({os.getenv('GEMINI_MODEL', 'default model')}): {msg}")
    return {"thread_id": body.thread_id, "answer": out["messages"][-1].text,   # .text joins Gemini content blocks
            "turns": len(out["messages"]) // 2}
