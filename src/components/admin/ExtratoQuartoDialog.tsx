import { useEffect, useMemo, useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Switch } from "@/components/ui/switch";
import { Label } from "@/components/ui/label";
import { Badge } from "@/components/ui/badge";

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const db = supabase as any;

interface Lancamento {
  id: string;
  data: string | null;
  item: string;
  quantidade: string | null;
  categoria: string | null;
  tipo: string | null;
  valor: number;
  estornado: boolean;
  diaria: boolean;
  origem: string | null;
  conta_tipo: string | null;
  titular: boolean;
  lancado_por: string | null;
  lancado_em: string | null;
}

const brl = (n: number) => n.toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
const dia = (iso: string | null) =>
  iso ? new Date(iso).toLocaleDateString("pt-BR", { weekday: "short", day: "2-digit", month: "2-digit" }) : "Sem data";
const hora = (iso: string | null) => (iso ? new Date(iso).toLocaleTimeString("pt-BR", { hour: "2-digit", minute: "2-digit" }) : "");
const ehCredito = (l: Lancamento) => /cr[ée]dito|pagamento|adiantamento|dep[óo]sito/i.test(`${l.tipo ?? ""}`);
// No TOTVS o débito (consumo, diária) vem negativo e o crédito (pagamento) positivo: aqui o consumo aparece positivo.
const valorVisivel = (l: Lancamento) => (/d.bito|estorno/i.test(`${l.tipo ?? ""}`) ? -Number(l.valor) : Number(l.valor));

/** Extrato do apto: o que foi lançado na conta no TOTVS (só para a equipe). */
export const ExtratoQuartoDialog = ({ uh, onClose }: { uh: string | null; onClose: () => void }) => {
  const [itens, setItens] = useState<Lancamento[] | null>(null);
  const [sync, setSync] = useState<string | null>(null);
  const [comDiarias, setComDiarias] = useState(false);

  useEffect(() => {
    if (!uh) return;
    setItens(null);
    (async () => {
      const [{ data, error }, { data: s }] = await Promise.all([
        db
          .from("pms_lancamentos")
          .select("id, data, item, quantidade, categoria, tipo, valor, estornado, diaria, origem, conta_tipo, titular, lancado_por, lancado_em")
          .eq("uh", uh)
          .order("data", { ascending: false }),
        db.from("pms_lancamentos_sync").select("sincronizado_em").maybeSingle(),
      ]);
      setItens(error ? [] : ((data ?? []) as Lancamento[]));
      setSync(s?.sincronizado_em ?? null);
    })();
  }, [uh]);

  const visiveis = useMemo(() => (itens ?? []).filter((l) => comDiarias || !l.diaria), [itens, comDiarias]);
  const resumo = useMemo(() => {
    const validos = (itens ?? []).filter((l) => !l.estornado);
    const consumo = validos.filter((l) => !l.diaria && /d.bito/i.test(l.tipo ?? "")).reduce((t, l) => t + valorVisivel(l), 0);
    const diarias = validos.filter((l) => l.diaria).reduce((t, l) => t + valorVisivel(l), 0);
    const creditos = validos.filter((l) => ehCredito(l)).reduce((t, l) => t + Math.abs(Number(l.valor)), 0);
    return { consumo, diarias, creditos };
  }, [itens]);
  const grupos = useMemo(() => {
    const m = new Map<string, Lancamento[]>();
    for (const l of visiveis) {
      const k = dia(l.data);
      m.set(k, [...(m.get(k) ?? []), l]);
    }
    return [...m.entries()];
  }, [visiveis]);

  return (
    <Dialog open={!!uh} onOpenChange={(v) => !v && onClose()}>
      <DialogContent className="max-h-[90vh] overflow-y-auto sm:max-w-2xl">
        <DialogHeader>
          <DialogTitle>Extrato do apto {uh}</DialogTitle>
          <DialogDescription>
            O que foi lançado na conta no TOTVS
            {sync ? ` · atualizado ${new Date(sync).toLocaleString("pt-BR", { day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" })}` : ""}
          </DialogDescription>
        </DialogHeader>

        {itens === null ? (
          <p className="text-sm text-muted-foreground">Carregando…</p>
        ) : itens.length === 0 ? (
          <p className="text-sm text-muted-foreground">
            Nenhum lançamento recebido para este apto. O extrato chega pelo script do TOTVS a cada 30 minutos.
          </p>
        ) : (
          <div className="space-y-4">
            <div className="grid grid-cols-3 gap-2 text-center">
              <div className="rounded-md border p-2">
                <div className="text-xs text-muted-foreground">Consumo</div>
                <div className="font-semibold tabular-nums">{brl(resumo.consumo)}</div>
              </div>
              <div className="rounded-md border p-2">
                <div className="text-xs text-muted-foreground">Diárias</div>
                <div className="font-semibold tabular-nums">{brl(resumo.diarias)}</div>
              </div>
              <div className="rounded-md border p-2">
                <div className="text-xs text-muted-foreground">Pagamentos/créditos</div>
                <div className="font-semibold tabular-nums">{brl(resumo.creditos)}</div>
              </div>
            </div>
            <div className="flex items-center gap-2">
              <Switch id="diarias" checked={comDiarias} onCheckedChange={setComDiarias} />
              <Label htmlFor="diarias" className="text-sm">Mostrar diárias</Label>
            </div>
            {grupos.map(([d, ls]) => (
              <div key={d}>
                <div className="mb-1 text-xs font-medium uppercase tracking-wide text-muted-foreground">{d}</div>
                <ul className="divide-y rounded-md border">
                  {ls.map((l) => (
                    <li key={l.id} className={`flex items-start gap-3 px-3 py-2 text-sm ${l.estornado ? "opacity-50" : ""}`}>
                      <div className="min-w-0 flex-1">
                        <div className={`font-medium ${l.estornado ? "line-through" : ""}`}>{l.quantidade && Number(String(l.quantidade).replace(",", ".")) !== 1 ? `${Number(String(l.quantidade).replace(",", "."))}× ` : ""}{l.item || "—"}</div>
                        <div className="text-xs text-muted-foreground">
                          {[hora(l.lancado_em || l.data), l.categoria, l.origem, l.tipo, l.lancado_por ? `por ${l.lancado_por}` : null, !l.titular && l.conta_tipo ? `conta ${l.conta_tipo}` : null]
                            .filter(Boolean)
                            .join(" · ")}
                        </div>
                      </div>
                      {l.estornado && <Badge variant="outline">Estornado</Badge>}
                      <span className={`whitespace-nowrap font-medium tabular-nums ${ehCredito(l) ? "text-green-700" : ""}`}>{brl(valorVisivel(l))}</span>
                    </li>
                  ))}
                </ul>
              </div>
            ))}
          </div>
        )}
      </DialogContent>
    </Dialog>
  );
};
