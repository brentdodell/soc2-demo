import { createServerClient } from "@supabase/ssr";
import { io } from "next/cache";
import { cookies } from "next/headers";

// One client per request, bound to the signed-in user's cookies. Every query
// it makes runs as that user, so Postgres RLS decides what comes back.
export async function createClient() {
  const cookieStore = await cookies();
  // Supabase checks token expiry against the clock. io() tells Next that
  // request-time work follows, so it stays out of prerendered output.
  await io();

  return createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!,
    {
      cookies: {
        getAll() {
          return cookieStore.getAll();
        },
        setAll(cookiesToSet) {
          try {
            cookiesToSet.forEach(({ name, value, options }) =>
              cookieStore.set(name, value, options),
            );
          } catch {
            // Server components can't set cookies. proxy.ts refreshes the
            // session on every request, so this is safe to ignore here.
          }
        },
      },
    },
  );
}
