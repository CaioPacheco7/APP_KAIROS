/**
 * Gera os prints do README e do LinkedIn usando a conta de demonstração.
 *
 *   npm install --no-save playwright-core
 *   node scripts/prints.mjs https://seu-deploy.vercel.app
 *
 * Usa o Chrome (ou o Edge) já instalado no computador. O deploy precisa ter o
 * botão "Entrar como visitante" (supabase/demo/README.md).
 */
import { mkdirSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { chromium } from "playwright-core";

const base = (process.argv[2] ?? "http://localhost:3000").replace(/\/$/, "");
const out = fileURLToPath(new URL("../docs/screenshots/", import.meta.url));
mkdirSync(out, { recursive: true });

const DESKTOP = { viewport: { width: 1600, height: 1000 }, deviceScaleFactor: 1.35 };
const PHONE = { viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true };

async function launch() {
  for (const channel of [process.env.BROWSER_CHANNEL, "chrome", "msedge"].filter(Boolean)) {
    try {
      return await chromium.launch({ channel });
    } catch {
      // tenta o próximo navegador
    }
  }
  throw new Error("Não encontrei o Chrome nem o Edge. Defina BROWSER_CHANNEL.");
}

const settle = async (page) => {
  await page.waitForLoadState("networkidle");
  await page.locator('[data-slot="skeleton"]').first().waitFor({ state: "detached" }).catch(() => {});
  await page.waitForTimeout(1500); // animações de entrada e gráficos
};

/** Uma visita já logada como visitante, no tema pedido. */
async function visit(browser, device, theme) {
  const context = await browser.newContext({
    ...device,
    locale: "pt-BR",
    timezoneId: "America/Sao_Paulo",
    colorScheme: theme,
  });
  await context.addInitScript((value) => {
    localStorage.setItem("theme", value);
    localStorage.setItem("kairos:instalar-dispensado", "1");
  }, theme);
  const page = await context.newPage();
  await page.goto(`${base}/entrar`);
  await page.getByRole("button", { name: "Entrar como visitante" }).click();
  await page.waitForURL(`${base}/`);
  return { context, page };
}

async function shot(page, path, name) {
  if (path !== null) await page.goto(base + path);
  await settle(page);
  // a faixa de aviso fica de fora: o print já é descrito como demonstração
  await page.addStyleTag({ content: "[data-demo-banner]{display:none!important}" });
  await page.screenshot({ path: out + name, type: "jpeg", quality: 86 });
  console.log("ok", name);
}

const browser = await launch();
try {
  const light = await visit(browser, DESKTOP, "light");
  await shot(light.page, "/", "01-inicio.jpg");
  await shot(light.page, "/dashboard", "02-financas.jpg");
  await shot(light.page, "/cartoes", "03-cartoes.jpg");
  await light.page.goto(`${base}/dashboard`);
  await settle(light.page);
  await light.page.keyboard.press("Control+K");
  await light.page.getByRole("combobox").fill("uber 23,90 ontem");
  await shot(light.page, null, "04-registro-rapido.jpg");
  await light.context.close();

  const phone = await visit(browser, PHONE, "light");
  await shot(phone.page, "/", "05-celular-inicio.jpg");
  await shot(phone.page, "/rotina", "06-celular-habitos.jpg");
  await phone.context.close();

  const dark = await visit(browser, DESKTOP, "dark");
  await shot(dark.page, "/mes", "07-tema-escuro.jpg");
  await dark.context.close();
} finally {
  await browser.close();
}
