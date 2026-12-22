import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

// The Rails equivalent of `before_action :authenticate_user!`. getUser() asks
// the Supabase Auth server to verify the session, rather than trusting the
// cookie's contents.
export async function requireUser() {
  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();

  if (!user) redirect("/login");
  return user;
}
