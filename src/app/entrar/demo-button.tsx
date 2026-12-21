"use client";

import { EyeIcon } from "lucide-react";
import { useFormStatus } from "react-dom";
import { Button } from "@/components/ui/button";
import { enterDemoAction } from "@/server/demo";

function Submit() {
  const { pending } = useFormStatus();
  return (
    <Button type="submit" variant="outline" disabled={pending} className="h-12 w-full rounded-full text-[0.9375rem] font-bold">
      <EyeIcon aria-hidden />
      {pending ? "Abrindo…" : "Entrar como visitante"}
    </Button>
  );
}

export function DemoButton() {
  return (
    <form action={enterDemoAction} className="grid gap-1.5">
      <Submit />
      <p className="text-center text-xs text-muted-foreground">Sem cadastro, com dados fictícios. Só para olhar.</p>
    </form>
  );
}
