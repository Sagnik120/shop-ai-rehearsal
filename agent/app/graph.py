"""The LangGraph workflow. Start simple: one LLM node. Add tools / RAG nodes as you build."""
import os

from langgraph.graph import START, MessagesState, StateGraph

SYSTEM = ("You are the shop's AI assistant. Help with orders, products and inventory. "
          "If you are not sure, say so.")

def make_llm():
    if os.getenv("LLM_MODE") == "fake":     # CI integration tests: no API key, no cost, same graph
        from langchain_core.language_models.fake_chat_models import FakeListChatModel
        return FakeListChatModel(responses=["This is a test reply from the fake LLM."])
    from langchain_google_genai import ChatGoogleGenerativeAI
    return ChatGoogleGenerativeAI(model=os.getenv("GEMINI_MODEL", "gemini-3.8-flash"),
                                  google_api_key=os.environ["GEMINI_API_KEY"].strip(),
                                  temperature=0.2)

def build_graph(llm, checkpointer):
    def assistant(state: MessagesState):
        reply = llm.invoke([("system", SYSTEM)] + state["messages"])
        return {"messages": [reply]}
    g = StateGraph(MessagesState)
    g.add_node("assistant", assistant)
    g.add_edge(START, "assistant")
    return g.compile(checkpointer=checkpointer)
