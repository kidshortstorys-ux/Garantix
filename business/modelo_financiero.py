"""Modelo financiero de Garantix: versión AUSTERA (hipótesis, no pronóstico).

Todas las cifras en MXN. Ejecutar:  python3 modelo_financiero.py
Genera resultados.txt (resumen) y proyeccion_mensual.csv (detalle mes a mes).

Principios:
  1. Arrancar con un gasto fijo de ~$22,000/mes (dentro del rango $20-30 mil).
  2. El gasto fijo SOLO sube de etapa cuando el ingreso neto de 3 meses
     seguidos ya lo puede pagar (regla de "escalón ganado").
  3. Marketing limitado a un porcentaje del ingreso; nunca adelantado.
  4. Supuestos de ingreso deliberadamente bajos (ver CONVERSION y CHURN).
  5. Utilidades: solo se reparten utilidades acumuladas, después de una
     reserva de 3 meses de gasto fijo. Hasta que el inversionista recupere
     su capital: 80 % reparto (todo para él) y 20 % reinversión. Después:
     60 % reparto (30 % inversionista, 70 % fundadores) y 40 % reinversión.
"""
import csv

# ---------------------------------------------------------------- precios
IVA = 0.16                # incluido en el precio al público
STORE_FEE = 0.15          # Apple Small Business Program y Google Play (suscripciones): 15 %
PRICES = {"mensual": 49.0, "anual": 399.0 / 12, "familiar": 79.0}
MIX = {"mensual": 0.60, "anual": 0.30, "familiar": 0.10}          # hipótesis


def net(p):
    """Precio con IVA -> lo que llega a Garantix (sin IVA y sin comisión de tienda)."""
    return p / (1 + IVA) * (1 - STORE_FEE)


GROSS_ARPU = sum(PRICES[k] * MIX[k] for k in PRICES)   # lo que paga el cliente
NET_ARPU = sum(net(PRICES[k]) * MIX[k] for k in PRICES)

# ------------------------------------------------------- costos variables
# Por suscriptor de pago al mes: IA (Haiku para escaneo + Sonnet para el
# asistente, ~6 MXN), nube Firebase (~0.6) y soporte/correo (~0.4).
# El plan Familiar cuesta ~2.5 veces más porque lo usan varias personas.
VAR_PER_PAYING = 7.0
VAR_SUB = VAR_PER_PAYING * (1 - MIX["familiar"]) + VAR_PER_PAYING * 2.5 * MIX["familiar"]
VAR_FREE = 0.10           # usuario gratis activo: Firestore + Storage + avisos (~0.05) con margen x2; sin IA
RC_FREE_TIER = 45_000     # RevenueCat: gratis hasta ~2,500 USD de ingreso al mes (verificar)
RC_FEE = 0.01             # 1 % del ingreso bruto por encima de ese límite

# --------------------------------------------------------------- impuestos
ISR_PM = 0.30             # ISR persona moral, con pérdidas fiscales amortizables
ISR_DIV = 0.10            # ISR adicional a dividendos pagados a personas físicas

# ----------------------------------------------------- inversión inicial
INITIAL = {
    "Constitución de S.A.S., e.firma y RFC": 3_000,
    "Registro de marca IMPI (2 clases, verificar tarifa vigente)": 7_000,
    "Aviso de privacidad y términos revisados por abogado": 10_000,
    "Cuenta Apple Developer (99 USD, 1er año)": 1_900,
    "Cuenta Google Play (25 USD, pago único)": 500,
    "Pruebas en dispositivos reales y ajustes finales (freelance)": 15_000,
    "Material de lanzamiento (video, capturas, página web)": 10_000,
}
INITIAL_TOTAL = sum(INITIAL.values())
RESERVE_MONTHS = 3        # reserva de caja = 3 meses de gasto fijo vigente

# ------------------------------------------- etapas de gasto fijo (MXN/mes)
# Se sube a la etapa i cuando el ingreso neto promedio de 3 meses >= umbral.
STAGES = [
    dict(name="1 Lanzamiento", threshold=0, mkt_org=5_000, mkt_cap=8_000, items={
        "Desarrollo y mantenimiento (freelance, ~40 h/mes)": 15_000,
        "Contabilidad y declaraciones": 3_000,
        "Nube base, dominio y correo": 800,
        "Cuentas de tiendas (prorrateo)": 200,
        "Herramientas (diseño, monitoreo)": 500,
        "Contingencia (10 %)": 2_000,
    }),
    dict(name="2 Tracción", threshold=0, mkt_org=8_000, mkt_cap=15_000, items={
        "Desarrollo y mantenimiento (freelance, ~60 h/mes)": 22_000,
        "Soporte a usuarios (medio tiempo)": 6_000,
        "Contabilidad y declaraciones": 3_500,
        "Nube base, dominio y correo": 1_200,
        "Herramientas": 800,
        "Contingencia": 1_500,
    }),
    dict(name="3 Crecimiento", threshold=0, mkt_org=15_000, mkt_cap=35_000, items={
        "Desarrollador de planta (junior-medio)": 35_000,
        "Soporte a usuarios": 10_000,
        "Contabilidad": 5_000,
        "Iguala legal (Profeco, datos personales)": 3_000,
        "Nube base y herramientas": 4_000,
        "Contingencia": 3_000,
    }),
    dict(name="4 Escala", threshold=0, mkt_org=25_000, mkt_cap=70_000, items={
        "Equipo de desarrollo (2 personas)": 60_000,
        "Sueldo del socio operador": 30_000,
        "Soporte y comunidad": 10_000,
        "Contabilidad y legal": 6_000,
        "Nube base y herramientas": 4_000,
    }),
    dict(name="5 Consolidación", threshold=0, mkt_org=40_000, mkt_cap=140_000, items={
        "Equipo de desarrollo (3 personas)": 95_000,
        "Sueldo del socio operador": 35_000,
        "Soporte y alianzas comerciales": 35_000,
        "Contabilidad y legal": 10_000,
        "Nube base, seguridad y auditorías": 10_000,
        "Contingencia": 5_000,
    }),
]
FIXED_MAX_SHARE = 0.45    # el gasto fijo de la siguiente etapa no puede pasar del 45 % del ingreso neto
for i, st in enumerate(STAGES):
    st["fixed"] = sum(st["items"].values())
    if i > 0:
        st["threshold"] = round(st["fixed"] / FIXED_MAX_SHARE / 1000) * 1000

# Marketing ORGÁNICO por etapa (contenido, ASO, alianzas con tiendas, premios
# por referir). Es lo que sostiene el crecimiento orgánico de cada escenario;
# el modelo NO le atribuye descargas extra para no inflar ingresos.
# Publicidad PAGADA solo si el escenario la hace rentable: LTV >= 2 x CAC.
PAID_MIN_LTV_CAC = 2.0
MKT_SHARE = 0.20          # publicidad pagada: hasta 20 % del ingreso neto del mes anterior

# ------------------------------------------------------------- escenarios
# org0: descargas orgánicas del mes 1 (ASO, contenido, alianzas, referidos)
# g1/g2: crecimiento mensual orgánico (meses 1-24 / 25-60)
# conv: % de descargas que terminan pagando (tras la prueba de 7 días)
# churn: % de suscriptores que cancelan cada mes
# cpi: costo por descarga con publicidad
SCEN = {
    # churn realista 7 %: 60 % mensual (~9 %), 30 % anual (~2.5 %), 10 % familiar (~6 %)
    "Conservador": dict(org0=400, g1=0.05, g2=0.015, conv=0.012, churn=0.09,  cpi=35, free_ret=0.20),
    "Realista":    dict(org0=600, g1=0.06, g2=0.020, conv=0.020, churn=0.07,  cpi=28, free_ret=0.25),
    "Optimista":   dict(org0=900, g1=0.08, g2=0.025, conv=0.030, churn=0.055, cpi=22, free_ret=0.30),
}
INVESTOR_EQUITY = 0.30    # hipótesis de negociación: 30 % para el inversionista
REINVEST = 0.40           # del excedente sobre la reserva
DISTRIBUTE = 0.60


def run(s, months=60):
    subs = free_active = 0.0
    org = s["org0"]
    stage = 0
    loss_pool = 0.0           # pérdidas fiscales por amortizar
    opcum = 0.0               # utilidad operativa acumulada (sin la inversión)
    allocated = 0.0           # utilidades ya asignadas a reinversión o reparto
    cash = INV_CAPITAL - INITIAL_TOTAL   # caja de la empresa
    reinvest_pool = 0.0
    inv_paid = founders_paid = 0.0
    rows = []
    for m in range(1, months + 1):
        if m > 1:
            org *= 1 + (s["g1"] if m <= 24 else s["g2"])
        prev = rows[-3:]
        avg_net = sum(r["net"] for r in prev) / len(prev) if prev else 0
        # Mientras el inversionista no recupere su capital, no se pasa de la etapa 2.
        max_stage = len(STAGES) - 1 if (not INV_CAPITAL or inv_paid >= INV_CAPITAL - 1) else 1
        while stage + 1 <= max_stage and len(prev) == 3 and avg_net >= STAGES[stage + 1]["threshold"]:
            stage += 1
        st = STAGES[stage]
        prev_net = rows[-1]["net"] if rows else 0
        ltv = (NET_ARPU - VAR_SUB) / s["churn"]
        paid_ok = ltv >= PAID_MIN_LTV_CAC * s["cpi"] / s["conv"]
        paid = min(st["mkt_cap"] - st["mkt_org"], MKT_SHARE * prev_net) if paid_ok else 0.0
        mkt = st["mkt_org"] + paid
        installs = org + paid / s["cpi"]
        new_paid = installs * s["conv"]
        subs = subs * (1 - s["churn"]) + new_paid
        free_active = free_active * 0.92 + installs * s["free_ret"]
        gross = subs * GROSS_ARPU
        iva = gross - gross / (1 + IVA)
        store = gross / (1 + IVA) * STORE_FEE
        netrev = subs * NET_ARPU
        var = subs * VAR_SUB + free_active * VAR_FREE + max(0, gross - RC_FREE_TIER) * RC_FEE
        fixed = st["fixed"]
        ebitda = netrev - var - mkt - fixed
        # ISR con amortización de pérdidas
        if ebitda < 0:
            loss_pool += -ebitda
            isr = 0.0
        else:
            used = min(loss_pool, ebitda)
            loss_pool -= used
            isr = ISR_PM * (ebitda - used)
        profit = ebitda - isr
        cash += profit
        opcum += profit
        # Política de utilidades
        reserve = RESERVE_MONTHS * fixed
        to_reinvest = to_investor = to_founders = div_tax = 0.0
        # Solo se reparten UTILIDADES: primero se cubren las pérdidas acumuladas.
        retained = opcum - allocated
        if INV_CAPITAL and retained > 0 and cash - reinvest_pool > reserve:
            excess = min(cash - reinvest_pool - reserve, retained)
            allocated += excess
            # Hasta recuperar el capital del inversionista: 80 % reparto / 20 % reinversión.
            share = 0.80 if inv_paid < INV_CAPITAL - 1 else DISTRIBUTE
            to_reinvest = excess * (1 - share)
            dist = excess * share
            cash -= dist                  # la reinversión se queda en caja
            reinvest_pool += to_reinvest   # fondo de reinversión: se queda en la empresa
            div_tax = dist * ISR_DIV
            dist_net = dist - div_tax
            pending = max(0.0, INV_CAPITAL - inv_paid) if INV_CAPITAL else 0.0
            first = min(pending, dist_net)
            rest = dist_net - first
            to_investor = first + rest * INVESTOR_EQUITY
            to_founders = rest * (1 - INVESTOR_EQUITY)
            inv_paid += to_investor
            founders_paid += to_founders
        rows.append(dict(
            m=m, stage=st["name"], installs=installs, new_paid=new_paid, subs=subs, free=free_active,
            gross=gross, iva=iva, store=store, net=netrev, var=var, mkt=mkt, fixed=fixed,
            ebitda=ebitda, isr=isr, profit=profit, cash=cash, opcum=opcum, reinvest=to_reinvest,
            div_tax=div_tax, investor=to_investor, founders=to_founders, fund=reinvest_pool,
            inv_cum=inv_paid, founders_cum=founders_paid))
    return rows


INV_CAPITAL = 0.0


def capital_needed(s):
    """Inversión = gastos iniciales + peor caja acumulada + reserva de 3 meses."""
    global INV_CAPITAL
    INV_CAPITAL = 0.0
    rows = run(s)
    worst = min(min(r["opcum"] for r in rows), 0)
    need = INITIAL_TOTAL + (-worst) + RESERVE_MONTHS * STAGES[0]["fixed"]
    return round(need / 10_000 + 0.4999) * 10_000, rows


def first(rows, cond):
    for r in rows:
        if cond(r):
            return r["m"]
    return None


def fmt(x):
    return f"{x:,.0f}"


if __name__ == "__main__":
    out = []
    p = out.append
    p(f"ARPU bruto (paga el cliente, con IVA) {GROSS_ARPU:.2f} | ARPU neto (llega a Garantix) {NET_ARPU:.2f}")
    p(f"Neto de $49: {net(49):.2f} | de $399/12: {net(399/12):.2f} | de $79: {net(79):.2f}")
    p(f"Costo variable por suscriptor (mezcla con Familiar): {VAR_SUB:.2f} | margen de contribución {NET_ARPU - VAR_SUB:.2f}")
    p(f"Inversión inicial única: {fmt(INITIAL_TOTAL)}")
    for st in STAGES:
        p(f"Etapa {st['name']}: fijo {fmt(st['fixed'])}/mes, marketing tope {fmt(st['mkt_cap'])}, se activa con ingreso neto >= {fmt(st['threshold'])}")
    summary = {}
    allrows = {}
    for name, s in SCEN.items():
        cap, _ = capital_needed(s)
        INV_CAPITAL = cap
        globals()["INV_CAPITAL"] = cap
        rows = run(s)
        allrows[name] = rows
        be = first(rows, lambda r: r["ebitda"] > 0)
        be_sust = None
        for r in rows:
            if all(x["ebitda"] > 0 for x in rows[r["m"] - 1:r["m"] + 2]):
                be_sust = r["m"]
                break
        payback = first(rows, lambda r: r["inv_cum"] >= cap - 1)
        ltv = (NET_ARPU - VAR_SUB) / s["churn"]
        mkt_tot = sum(r["mkt"] for r in rows)
        tot_new = sum(r["new_paid"] for r in rows)
        cac = mkt_tot / tot_new            # costo de marketing por suscriptor nuevo (todo el marketing)
        cac_paid = s["cpi"] / s["conv"]    # si se comprara con publicidad
        p(f"\n== {name}: inversión requerida {fmt(cap)} | 1er mes EBITDA>0 {be} (sostenido desde {be_sust}) "
          f"| inversionista recupera capital en mes {payback} | LTV {ltv:.0f} | costo de marketing por suscriptor {cac:.0f} (LTV/CAC {ltv/cac:.1f}) | CAC con publicidad {cac_paid:.0f}")
        for y in range(1, 6):
            yr = rows[(y - 1) * 12:y * 12]
            S = lambda k: sum(r[k] for r in yr)
            end = yr[-1]
            p(f" Año {y} [{end['stage']}]: descargas {fmt(S('installs'))} | suscriptores fin {fmt(end['subs'])} | "
              f"cobrado {fmt(S('gross'))} - IVA {fmt(S('iva'))} - tiendas {fmt(S('store'))} = neto {fmt(S('net'))} | "
              f"variables {fmt(S('var'))} marketing {fmt(S('mkt'))} fijos {fmt(S('fixed'))} | EBITDA {fmt(S('ebitda'))} "
              f"ISR {fmt(S('isr'))} utilidad {fmt(S('profit'))} | reinversión {fmt(S('reinvest'))} "
              f"ISR dividendos {fmt(S('div_tax'))} inversionista {fmt(S('investor'))} socios {fmt(S('founders'))}")
        tramo1 = INITIAL_TOTAL + max(0, -rows[11]["opcum"]) + RESERVE_MONTHS * STAGES[0]["fixed"]
        p(f" Tramo 1 (meses 1-12): {fmt(tramo1)} | suscriptores mes 12: {fmt(rows[11]['subs'])} | caja mínima acumulada {fmt(min(r['opcum'] for r in rows))} en mes {min(rows, key=lambda r: r['opcum'])['m']}")
        summary[name] = dict(cap=cap, be=be, be_sust=be_sust, payback=payback, ltv=ltv, cac=cac)
    # Sensibilidad: mes de equilibrio sostenido (escenario realista) según conversión y cancelación
    p("\nSensibilidad (Realista): mes del primer EBITDA positivo según conversión (filas) y cancelación mensual (columnas)")
    churns = [0.09, 0.07, 0.05]
    p("conv \\ churn  " + "  ".join(f"{c:.0%}" for c in churns))
    for conv in [0.015, 0.02, 0.03, 0.04]:
        cells = []
        for c in churns:
            sc = dict(SCEN["Realista"], conv=conv, churn=c)
            globals()["INV_CAPITAL"] = 0.0
            be = first(run(sc), lambda r: r["ebitda"] > 0)
            cells.append(str(be) if be else ">60")
        p(f"{conv:.1%}          " + "   ".join(cells))
    # Variante: socio desarrollador (sin freelance en etapa 1)
    dev_key = "Desarrollo y mantenimiento (freelance, ~40 h/mes)"
    saved = STAGES[0]["items"][dev_key]
    STAGES[0]["items"][dev_key] = 0
    STAGES[0]["fixed"] = sum(STAGES[0]["items"].values())
    p(f"\nVariante: un socio programa en la etapa 1 (fijo {fmt(STAGES[0]['fixed'])}/mes)")
    for name, sc in SCEN.items():
        cap, rows = capital_needed(sc)
        globals()["INV_CAPITAL"] = cap
        rows = run(sc)
        p(f" {name}: inversión {fmt(cap)} | 1er EBITDA>0 mes {first(rows, lambda r: r['ebitda'] > 0)} | recupera capital mes {first(rows, lambda r: r['inv_cum'] >= cap - 1)}")
    STAGES[0]["items"][dev_key] = saved
    STAGES[0]["fixed"] = sum(STAGES[0]["items"].values())
    text = "\n".join(out)
    print(text)
    with open("resultados.txt", "w") as f:
        f.write(text + "\n")
    with open("proyeccion_mensual.csv", "w", newline="") as f:
        keys = list(next(iter(allrows.values()))[0].keys())
        w = csv.writer(f)
        w.writerow(["escenario"] + keys)
        for name, rows in allrows.items():
            for r in rows:
                w.writerow([name] + [round(v, 2) if isinstance(v, float) else v for v in r.values()])
