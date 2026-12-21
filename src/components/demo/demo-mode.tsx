"use client";

import { EyeIcon } from "lucide-react";
import { useEffect, useSyncExternalStore } from "react";
import { allowedInDemo, isDemoBrowser } from "@/lib/demo";
import { showDemoNotice } from "./notice";

const subscribe = () => () => {};

/**
 * Faixa do modo demonstração. Também segura os envios de formulário antes de
 * chegarem ao servidor, para a pessoa receber um aviso claro em vez de um erro.
 * (Quem impede a gravação de verdade é o banco.)
 */
export function DemoMode() {
  const demo = useSyncExternalStore(subscribe, isDemoBrowser, () => false);

  useEffect(() => {
    if (!demo) return;
    const onSubmit = (event: SubmitEvent) => {
      const form = event.target as HTMLFormElement;
      if (allowedInDemo(form.getAttribute("method"), form.getAttribute("action"))) return;
      // na captura da janela, antes do React: a ação nem chega a ser chamada
      event.preventDefault();
      event.stopPropagation();
      const text = form.hasAttribute("data-demo-capture") ? new FormData(form).get("text") : null;
      showDemoNotice(typeof text === "string" ? text : undefined);
    };
    window.addEventListener("submit", onSubmit, true);
    return () => window.removeEventListener("submit", onSubmit, true);
  }, [demo]);

  if (!demo) return null;
  return (
    <p data-demo-banner className="mb-4 flex items-center gap-2 rounded-full border border-gold-fill/40 bg-gold-soft px-3.5 py-2 text-xs font-bold text-gold">
      <EyeIcon className="size-4 shrink-0" aria-hidden />
      Modo demonstração: dados fictícios, só para explorar. Nada é salvo.
    </p>
  );
}
