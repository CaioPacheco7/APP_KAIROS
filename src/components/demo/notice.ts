import { toast } from "sonner";
import { parseCapture } from "@/lib/capture/parse";
import { capturePreview } from "@/lib/capture/preview";
import { todayISO } from "@/lib/dates";
import { demoMessage } from "@/lib/demo";

/**
 * Aviso de "nada é salvo". Se veio um texto do registro rápido, mostra o que o
 * interpretador entendeu (a parte interessante continua visível na demonstração).
 */
export function showDemoNotice(text?: string) {
  const today = todayISO();
  const trimmed = text?.trim();
  const preview = trimmed ? capturePreview(parseCapture(trimmed, today), today) : null;
  toast.info(demoMessage(preview), { id: "demo" });
}
