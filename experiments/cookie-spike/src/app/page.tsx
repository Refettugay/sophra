import Link from "next/link";
import { createClient } from "@/lib/supabase/server";
import { SignOutButton } from "./SignOutButton";

const label = process.env.NEXT_PUBLIC_SPIKE_LABEL || "?";
const otherSpikeUrl = process.env.NEXT_PUBLIC_OTHER_SPIKE_URL || "#";
const cookieDomain = process.env.NEXT_PUBLIC_COOKIE_DOMAIN || "(not set)";
const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL || "(not set)";

export default async function Home() {
  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();

  return (
    <div className="card">
      <div className="label">Cookie sharing spike</div>
      <h1>
        This is spike <span className="ltr">{label}</span>
      </h1>

      {user ? (
        <div className="status signed-in">
          Signed in as <strong>{user.email}</strong>
        </div>
      ) : (
        <div className="status signed-out">
          Not signed in on this subdomain
        </div>
      )}

      <div className="actions">
        {user ? (
          <>
            <a className="btn btn-primary" href={otherSpikeUrl}>
              Open other spike
            </a>
            <SignOutButton />
          </>
        ) : (
          <Link className="btn btn-primary" href="/login">
            Sign in here
          </Link>
        )}
      </div>

      <div className="meta">
        <dl>
          <dt>Cookie domain:</dt>
          <dd>{cookieDomain}</dd>
          <dt>Supabase project:</dt>
          <dd>{supabaseUrl}</dd>
          <dt>Other spike URL:</dt>
          <dd>{otherSpikeUrl}</dd>
        </dl>
      </div>
    </div>
  );
}
