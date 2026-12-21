import { cookies } from "next/headers";
import { NextResponse } from "next/server";
import { DEMO_COOKIE } from "@/lib/demo";
import { createClient } from "@/lib/supabase/server";
import { clearOnboardedCookie } from "@/server/core/onboarding-cookie";

export async function POST(request: Request) {
  const supabase = await createClient();
  const store = await cookies();
  // a conta de demonstração é compartilhada: sair encerra só esta visita
  const demo = store.get(DEMO_COOKIE)?.value === "1";
  await supabase.auth.signOut(demo ? { scope: "local" } : undefined);
  store.delete(DEMO_COOKIE);
  await clearOnboardedCookie();
  return NextResponse.redirect(new URL("/entrar", request.url), 303);
}
