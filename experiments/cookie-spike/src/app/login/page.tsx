"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";

const label = process.env.NEXT_PUBLIC_SPIKE_LABEL || "?";

export default function LoginPage() {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function onSubmit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    const supabase = createClient();
    const { error } = await supabase.auth.signInWithPassword({
      email,
      password,
    });
    if (error) {
      setError(error.message);
      setBusy(false);
    } else {
      router.push("/");
      router.refresh();
    }
  }

  return (
    <div className="card">
      <div className="label">Sign in</div>
      <h1>
        Sign in to spike <span className="ltr">{label}</span>
      </h1>

      <form onSubmit={onSubmit}>
        <input
          type="email"
          required
          autoFocus
          placeholder="Email"
          value={email}
          onChange={(e) => setEmail(e.target.value)}
        />
        <input
          type="password"
          required
          placeholder="Password"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
        />
        <button className="btn btn-primary" type="submit" disabled={busy}>
          {busy ? "Signing in..." : "Sign in"}
        </button>
        {error && (
          <p style={{ color: "#A32D2D", fontSize: 13, marginTop: 4 }}>{error}</p>
        )}
      </form>

      <p style={{ marginTop: 20, fontSize: 12, color: "#6B6358", lineHeight: 1.5 }}>
        No account yet? Create one in the Supabase dashboard:
        <br />
        Authentication → Users → Add user → Auto confirm email.
      </p>
    </div>
  );
}
