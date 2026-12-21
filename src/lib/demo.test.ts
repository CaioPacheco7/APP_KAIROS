import { describe, expect, it } from "vitest";
import { allowedInDemo, demoCredentials, demoMessage, hasDemoCookie } from "./demo";

describe("modo demonstração", () => {
  it("reconhece o cookie de visita sem confundir com outros", () => {
    expect(hasDemoCookie("tema=1; kairos_demo=1")).toBe(true);
    expect(hasDemoCookie("kairos_demo=0")).toBe(false);
    expect(hasDemoCookie("outro_kairos_demo=1")).toBe(false);
    expect(hasDemoCookie("")).toBe(false);
  });

  it("só existe quando o servidor tem e-mail e senha do visitante", () => {
    expect(demoCredentials({})).toBeNull();
    expect(demoCredentials({ DEMO_EMAIL: "v@kairos.example" })).toBeNull();
    expect(demoCredentials({ DEMO_EMAIL: " v@kairos.example ", DEMO_PASSWORD: "s" })).toEqual({
      email: "v@kairos.example",
      password: "s",
    });
  });

  it("deixa passar só filtros e o botão de sair", () => {
    expect(allowedInDemo("get", null)).toBe(true);
    expect(allowedInDemo("post", "/auth/sair")).toBe(true);
    // formulários com Server Action chegam sem método, ou com POST
    expect(allowedInDemo(null, null)).toBe(false);
    expect(allowedInDemo("POST", "")).toBe(false);
  });

  it("mostra o que o interpretador entendeu, se houver", () => {
    expect(demoMessage({ title: "Gasto de R$ 50,00", detail: "Alimentação fora · hoje" })).toBe(
      "Entendi: Gasto de R$ 50,00 · Alimentação fora · hoje. Na demonstração nada é salvo.",
    );
    expect(demoMessage(null)).toContain("nada é salvo");
  });
});
