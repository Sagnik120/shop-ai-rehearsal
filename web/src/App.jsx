// Rehearsal page: proves web -> api -> agent -> Gemini -> Neon all work on Cloud Run.
// Tomorrow this folder is replaced by your real React app (keep index.html's config.js line,
// src/api.js, the Dockerfile and nginx/).
import { useEffect, useState } from "react";
import { api, API_URL, COMMIT } from "./api.js";

export default function App() {
  const [version, setVersion] = useState(null);
  const [db, setDb] = useState("...");
  const [msg, setMsg] = useState("Hi! What can you help me with?");
  const [answer, setAnswer] = useState("");
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    api("/api/v1/version").then(setVersion).catch((e) => setVersion({ error: e.message }));
    api("/api/health/db").then((r) => setDb(r.db)).catch((e) => setDb(e.message));
  }, []);

  async function ask() {
    setBusy(true); setAnswer("");
    try {
      const r = await api("/api/v1/assistant/chat", {
        method: "POST", body: JSON.stringify({ thread_id: "demo-1", message: msg }) });
      setAnswer(`${r.answer}   (turn ${r.turns})`);
    } catch (e) { setAnswer("Error: " + e.message); }
    setBusy(false);
  }

  return (
    <main style={{ fontFamily: "system-ui", maxWidth: 680, margin: "40px auto", padding: 16 }}>
      <h1>Shop AI — cloud rehearsal</h1>
      <p>API: <code>{API_URL}</code></p>
      <p>API version: <code>{JSON.stringify(version)}</code></p>
      <p>Database: <b>{db}</b></p>
      <textarea rows={3} style={{ width: "100%" }} value={msg} onChange={(e) => setMsg(e.target.value)} />
      <button onClick={ask} disabled={busy}>{busy ? "Thinking..." : "Ask the agent"}</button>
      <p style={{ whiteSpace: "pre-wrap" }}>{answer}</p>
      <footer style={{ marginTop: 40, color: "#888" }}>web commit: {COMMIT}</footer>
    </main>
  );
}
