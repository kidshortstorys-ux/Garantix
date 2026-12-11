"""Modelo financiero de Garantix (hipótesis, no pronóstico).
Todas las cifras en MXN. Ejecutar: python3 modelo_financiero.py
"""
IVA = 0.16
STORE_FEE = 0.15          # Apple Small Business Program / Google suscripciones (verificar)
PRICES = {"mensual": 49, "anual": 399 / 12, "familiar": 79}
MIX = {"mensual": 0.60, "anual": 0.30, "familiar": 0.10}   # hipótesis

def net(p):  # precio con IVA incluido -> neto que recibe Garantix
    return p / (1 + IVA) * (1 - STORE_FEE)

GROSS_ARPU = sum(PRICES[k] * MIX[k] for k in PRICES)          # lo que paga el cliente (con IVA)
NET_ARPU = sum(net(PRICES[k]) * MIX[k] for k in PRICES)        # lo que llega a Garantix
VAR_PAID = 7.0     # IA + nube + soporte por suscriptor/mes (hipótesis)
VAR_FREE = 0.4     # nube + IA limitada por usuario gratis activo/mes
ISR = 0.30

SCEN = {
  # org0: descargas orgánicas/alianzas mes 1; g1/g2: crecimiento mensual (meses 1-24 / 25-60)
  # mkt_mult: escala del presupuesto de publicidad; cpi: costo por descarga pagada
  "Conservador": dict(org0=400,  g1=0.06, g2=0.02,  conv=0.015, churn=0.09, cpi=35, mkt_mult=0.7, free_ret=0.25),
  "Intermedio":  dict(org0=800,  g1=0.08, g2=0.03,  conv=0.03,  churn=0.07, cpi=28, mkt_mult=1.0, free_ret=0.30),
  "Optimista":   dict(org0=1500, g1=0.10, g2=0.035, conv=0.05,  churn=0.05, cpi=22, mkt_mult=1.3, free_ret=0.35),
}
MKT_BUDGET = {1: 30_000, 2: 80_000, 3: 150_000, 4: 250_000, 5: 250_000}   # MXN/mes por año
FIXED = {1: 80_000, 2: 140_000, 3: 200_000, 4: 280_000, 5: 280_000}       # equipo, legal, herramientas

def run(s, months=60):
    subs = free_active = cash = cum_profit = 0.0; org = s["org0"]; cum = 0
    rows = []; breakeven = None
    for m in range(1, months + 1):
        y = (m - 1) // 12 + 1
        if m > 1: org *= 1 + (s["g1"] if m <= 24 else s["g2"])
        # Disciplina de gasto: el presupuesto del año es un TOPE; se gasta solo si el ingreso lo sostiene
        prev_net = rows[-1]["net"] if rows else 0
        mkt = min(MKT_BUDGET[y] * s["mkt_mult"], max(30_000, 0.40 * prev_net))
        inst = org + mkt / s["cpi"]
        cum += inst
        new_paid = inst * s["conv"]
        subs = subs * (1 - s["churn"]) + new_paid
        free_active = free_active * 0.92 + inst * s["free_ret"]
        gross = subs * GROSS_ARPU; netrev = subs * NET_ARPU
        var = subs * VAR_PAID + free_active * VAR_FREE
        fx = min(FIXED[y], max(80_000, 0.45 * prev_net)) + 0.10 * netrev
        ebitda = netrev - var - mkt - fx
        tax = ISR * ebitda if (ebitda > 0 and cum_profit > 0) else 0
        cum_profit += ebitda; cash += ebitda - tax
        if breakeven is None and ebitda > 0: breakeven = m
        rows.append(dict(m=m, inst=inst, cum=cum, subs=subs, gross=gross, net=netrev, mkt=mkt, var=var,
                         fx=fx, ebitda=ebitda, tax=tax, cash=cash, new_paid=new_paid))
    return rows, breakeven

if __name__ == "__main__":
    print(f"ARPU bruto {GROSS_ARPU:.2f} | ARPU neto {NET_ARPU:.2f} | neto 49 mensual {net(49):.2f}")
    for name, s in SCEN.items():
        rows, be = run(s)
        tot_mkt = sum(r["mkt"] for r in rows); tot_new = sum(r["new_paid"] for r in rows)
        cac = tot_mkt / tot_new
        ltv = (NET_ARPU - VAR_PAID) / s["churn"]
        mincash = min(r["cash"] for r in rows)
        print(f"\n== {name}: CAC por suscriptor {cac:.0f} | LTV {ltv:.0f} | LTV/CAC {ltv/cac:.1f} | primer mes EBITDA>0: {be} | caja mínima {mincash:,.0f}")
        for M in (12, 24, 36, 60):
            r = rows[M-1]; yr = rows[M-12:M]
            print(f" m{M}: descargas acum {r['cum']:,.0f} subs {r['subs']:,.0f} MRR bruto {r['gross']:,.0f} neto {r['net']:,.0f} "
                  f"| año: ingreso neto {sum(x['net'] for x in yr):,.0f} costos {sum(x['mkt']+x['var']+x['fx'] for x in yr):,.0f} "
                  f"EBITDA {sum(x['ebitda'] for x in yr):,.0f} ISR {sum(x['tax'] for x in yr):,.0f} | caja acum {r['cash']:,.0f}")
