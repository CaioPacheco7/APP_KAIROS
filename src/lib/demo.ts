/**
 * Modo demonstração: um visitante entra numa conta com dados fictícios, só
 * para olhar. Quem garante o "somente leitura" é o banco
 * (supabase/demo/demo.sql); aqui só se cuida de entrar e de avisar na tela.
 */

/** Marca, no navegador, que a visita atual é de demonstração (não é segurança). */
export const DEMO_COOKIE = "kairos_demo";

export function hasDemoCookie(cookies: string): boolean {
  return cookies.split(";").some((c) => c.trim() === `${DEMO_COOKIE}=1`);
}

export function isDemoBrowser(): boolean {
  return typeof document !== "undefined" && hasDemoCookie(document.cookie);
}

/** Conta de visitante configurada no servidor (sem as duas variáveis, não há demonstração). */
export function demoCredentials(
  env: Record<string, string | undefined> = process.env,
): { email: string; password: string } | null {
  const email = env.DEMO_EMAIL?.trim();
  const password = env.DEMO_PASSWORD;
  return email && password ? { email, password } : null;
}

/** Envios de formulário que o visitante pode fazer: filtros (GET) e sair. */
export function allowedInDemo(method: string | null, action: string | null): boolean {
  return method?.toLowerCase() === "get" || action === "/auth/sair";
}

export function demoMessage(preview?: { title: string; detail: string } | null): string {
  return preview
    ? `Entendi: ${preview.title} · ${preview.detail}. Na demonstração nada é salvo.`
    : "Modo demonstração: dá para explorar tudo, mas nada é salvo.";
}
