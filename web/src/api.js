// Where is the API?  Cloud Run: from /config.js (env var API_URL on the web service).
// Local dev: VITE_API_URL in web/.env, else localhost:8000.
const cfg = window.APP_CONFIG || {};
export const API_URL =
  cfg.apiUrl !== undefined && cfg.apiUrl !== "" ? cfg.apiUrl
  : (import.meta.env.VITE_API_URL || "http://localhost:8000");
export const COMMIT = cfg.commit || "dev";   // show it in the footer: proves which deploy is live

export async function api(path, options = {}) {
  const token = localStorage.getItem("token");
  const res = await fetch(`${API_URL}${path}`, {
    ...options,
    headers: { "Content-Type": "application/json",
               ...(token ? { Authorization: `Bearer ${token}` } : {}),
               ...(options.headers || {}) },
  });
  if (!res.ok) throw new Error(`${res.status} ${await res.text()}`);
  return res.json();
}
