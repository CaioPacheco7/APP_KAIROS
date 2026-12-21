"use server";

import { cookies } from "next/headers";
import { redirect } from "next/navigation";
import { DEMO_COOKIE, demoCredentials } from "@/lib/demo";
import { createClient } from "@/lib/supabase/server";
import { clearOnboardedCookie } from "./core/onboarding-cookie";

/** "Entrar como visitante": login na conta de demonstração, sem cadastro. */
export async function enterDemoAction(): Promise<void> {
  const credentials = demoCredentials();
  if (!credentials) redirect("/entrar");

  const db = await createClient();
  const { error } = await db.auth.signInWithPassword(credentials);
  if (error) redirect("/entrar?erro=demo");

  // Só segue se o banco confirmar que esta conta é somente leitura (demo.sql aplicado).
  const { data: readOnly } = await db.rpc("is_demo_account");
  if (readOnly !== true) {
    await db.auth.signOut({ scope: "local" });
    redirect("/entrar?erro=demo");
  }

  await clearOnboardedCookie();
  (await cookies()).set(DEMO_COOKIE, "1", {
    path: "/",
    sameSite: "lax",
    secure: process.env.NODE_ENV === "production",
    // dura o mesmo que os cookies de sessão do Supabase
    maxAge: 60 * 60 * 24 * 400,
  });
  redirect("/");
}
