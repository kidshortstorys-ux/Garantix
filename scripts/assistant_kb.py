# Fuente única de la base de conocimiento del asistente (modo sin IA).
# Genera app/lib/domain/assistant_kb.dart y prototype/kb.js (snippet).
import json, sys, unicodedata, re

def norm(s):
    s = unicodedata.normalize('NFD', s.lower())
    s = ''.join(c for c in s if unicodedata.category(c) != 'Mn')
    return re.sub(r'\s+', ' ', re.sub(r'[^a-z0-9ñ ]', ' ', s.replace('ñ','n'))).strip()

Q = {  # preguntas de ejemplo (botones); cada una debe caer en su tema
 'minimo': '¿Cuánto dura como mínimo una garantía?',
 'remedios': 'Mi producto falla, ¿qué puedo pedir?',
 'profeco': '¿Qué hago si la tienda se niega?',
 'sin_ticket': 'Perdí mi ticket, ¿todavía tengo garantía?',
 'devolucion': '¿Puedo devolver algo que no me gustó?',
 'compras_linea': 'Compré por internet, ¿qué derechos tengo?',
 'reparacion_tiempo': '¿Cuánto tiempo pueden tardar en repararlo?',
 'bonificacion': '¿Me deben dar una compensación?',
 'garantia_extendida': '¿Me conviene la garantía extendida?',
 'usado': '¿Los productos usados o de exhibición tienen garantía?',
 'reclamar_pasos': '¿Cómo reclamo una garantía paso a paso?',
 'que_llevar': '¿Qué documentos llevo para reclamar?',
 'escrito': '¿La garantía tiene que estar por escrito?',
 'vencen': '¿Qué garantías están por vencer?',
 'app_escanear': '¿Cómo escaneo un ticket?',
 'app_avisos': '¿Cómo cambio los avisos de vencimiento?',
 'app_devolucion': '¿Cómo me avisan del plazo de devolución?',
 'app_reclamar': '¿Cómo hago una reclamación en la app?',
 'app_planes': '¿Cuánto cuesta Premium?',
 'app_familia': '¿Cómo funciona el plan Familiar?',
 'app_datos': '¿Quién puede ver mis tickets?',
 'app_dinero': '¿Qué es Mi dinero?',
 'app_confirmar': '¿Por qué dice que mi garantía no es verificable?',
}

T = [
 dict(id='minimo', legal=True, title='Plazo mínimo de garantía',
  body='La LFPC (art. 77) establece que la garantía no puede ser menor a 90 días desde que recibes el producto. Si la tienda o el fabricante ofrecen un plazo mayor, aplica el plazo ofrecido. El plazo exacto de tu producto está en su póliza o en tu comprobante.',
  kw=['minimo','minima','90 dias','cuanto dura','duracion','cuanto tiempo dura','plazo de garantia','dura la garantia','tiempo de garantia'],
  next=['remedios','escrito','app_confirmar']),
 dict(id='escrito', legal=True, title='La garantía debe constar por escrito',
  body='La garantía debe estar por escrito y en español, y decir qué cubre, cuánto dura, sus condiciones y dónde hacerla válida. Pide siempre la póliza al comprar y guárdala junto con tu comprobante; en Garantix puedes guardar ambos.',
  kw=['poliza','por escrito','escrito','espanol','condiciones','que cubre','cobertura'],
  next=['sin_ticket','minimo','app_escanear']),
 dict(id='remedios', legal=True, title='Reparación, reposición o devolución',
  body='Si el producto tiene un defecto de fabricación o no cumple con lo que te ofrecieron, puedes pedir que lo reparen, que te lo cambien por otro o que te devuelvan lo que pagaste, según el caso (LFPC art. 92). Describe la falla por escrito y conserva evidencia (fotos o video).',
  kw=['falla','fallo','defecto','descompuso','descompuesto','no funciona','no prende','no enciende','se rompio','roto','reparar','reparacion','reposicion','cambio','cambiar','reembolso','que puedo pedir','mis derechos'],
  next=['reclamar_pasos','bonificacion','reparacion_tiempo']),
 dict(id='bonificacion', legal=True, title='Bonificación',
  body='Cuando procede la reparación, la reposición o la devolución por un defecto, además tienes derecho a una bonificación que no puede ser menor al 20% del precio que pagaste (LFPC art. 92 Ter).',
  kw=['bonificacion','compensacion','compensar','indemnizacion','20','porcentaje','me deben dar','me deben pagar'],
  next=['remedios','profeco','app_reclamar']),
 dict(id='reparacion_tiempo', legal=True, title='Tiempo de reparación',
  body='El tiempo que el producto pasa en reparación bajo garantía no cuenta dentro del plazo de la garantía (LFPC art. 81). Pide un comprobante de recepción con la fecha y la falla descrita. Si la reparación se alarga sin explicación o el producto vuelve a fallar, puedes pedir orientación a Profeco.',
  kw=['tarda','tardan','tardar','cuanto tiempo','reparando','en reparacion','servicio tecnico','taller','dias habiles','se tardan'],
  next=['profeco','que_llevar','remedios']),
 dict(id='profeco', legal=True, title='Si el comercio se niega',
  body='Puedes presentar una queja ante la Procuraduría Federal del Consumidor (Profeco): en línea, en una de sus oficinas o por el Teléfono del Consumidor, 55 5568 8722 (CDMX) y 800 468 8722 (resto del país). Para algunos proveedores también existe Concilianet, su servicio de conciliación en línea. Lleva tu comprobante, la póliza y la evidencia del problema.',
  kw=['profeco','queja','quejarme','denuncia','demanda','se niega','se niegan','no quieren','no me quieren','rechazo','rechazaron','no me hacen caso','no responden','concilianet','abogado'],
  next=['que_llevar','reclamar_pasos','app_reclamar']),
 dict(id='sin_ticket', legal=False, title='Si perdiste el ticket',
  body='Sin ticket la reclamación es más difícil, pero otras pruebas de compra pueden ayudarte: la factura electrónica (CFDI) en el portal del SAT, el estado de cuenta de tu tarjeta, el correo de confirmación de la compra o la póliza sellada por la tienda. Pregunta en la tienda qué aceptan y, si se niegan, pide orientación a Profeco. Para la próxima, escanea el ticket en Garantix en cuanto compres: los tickets térmicos se borran con el tiempo.',
  kw=['perdi','perdido','sin ticket','no tengo ticket','no tengo el ticket','no tengo factura','sin factura','se borro','borrado','ticket borrado','comprobante perdido'],
  next=['app_escanear','profeco','escrito']),
 dict(id='devolucion', legal=False, title='Devolver un producto sin defecto',
  body='Si el producto no tiene ningún defecto y solo quieres devolverlo (no te gustó, no te quedó, te arrepentiste), depende de la política de devoluciones de la tienda: suele venir en el ticket o en su sitio web, con un plazo en días. Revísala pronto. Si registras ese plazo en Garantix, te avisamos antes de que se cierre.',
  kw=['devolver','devolucion','regresar','no me gusto','no me quedo','arrepenti','me arrepenti','cambio de talla','talla'],
  next=['app_devolucion','compras_linea','remedios']),
 dict(id='compras_linea', legal=True, title='Compras por internet',
  body='Las compras en línea también tienen garantía. En ventas a domicilio, por correo o por teléfono, la LFPC (art. 56) da 5 días hábiles desde que recibes el producto para cancelar la compra sin responsabilidad; si eso aplica a tu compra por internet depende del caso, así que revisa también la política de devoluciones del sitio o del vendedor. Guarda el correo de confirmación y la factura: sirven como comprobante.',
  kw=['internet','en linea','online','amazon','mercado libre','mercadolibre','pagina web','sitio web','tienda en linea','paqueteria','envio','me llego','llego danado'],
  next=['devolucion','sin_ticket','profeco']),
 dict(id='garantia_extendida', legal=False, title='Garantía extendida',
  body='La garantía extendida es un servicio adicional que se paga aparte; no sustituye la garantía que ya tienes por ley y por el fabricante. Antes de comprarla revisa qué cubre, quién la da (la tienda o una aseguradora), desde cuándo empieza y qué exclusiones tiene. Si la compras, guarda su contrato en Garantix junto con el producto.',
  kw=['extendida','garantia extendida','aseguradora','proteccion adicional','plan de proteccion','conviene comprar'],
  next=['minimo','escrito','app_escanear']),
 dict(id='usado', legal=False, title='Productos usados, reacondicionados o de exhibición',
  body='Antes de comprar un producto usado, reacondicionado o de exhibición, pide por escrito si tiene garantía, cuánto dura y quién la da. Que el comprobante diga claramente su condición te protege si después hay un problema. Registra esa garantía en Garantix con su evidencia.',
  kw=['usado','usados','reacondicionado','reacondicionados','seminuevo','exhibicion','segunda mano','open box'],
  next=['escrito','minimo','app_escanear']),
 dict(id='reclamar_pasos', legal=False, title='Cómo reclamar paso a paso',
  body='1. Revisa que la garantía siga vigente y qué cubre.\n2. Reúne tu comprobante, la póliza y fotos o video de la falla.\n3. Acude a la tienda o al centro de servicio que indica la póliza y pide por escrito la reparación, el cambio o la devolución.\n4. Pide un comprobante de recepción con fecha.\n5. Anota cada respuesta. Si se niegan, acude a Profeco.\nEn Garantix puedes llevar todo esto en una reclamación y generar la carta en PDF.',
  kw=['como reclamo','como reclamar','reclamar','reclamo','reclamacion','hacer valida','hacer valer','paso a paso'],
  next=['que_llevar','app_reclamar','profeco']),
 dict(id='que_llevar', legal=False, title='Qué llevar para reclamar',
  body='Lleva el comprobante de compra (ticket o factura), la póliza de garantía, el producto con sus accesorios si es posible, fotos o video de la falla y una identificación. Si ya reclamaste antes, lleva también los comprobantes de recepción. En Garantix tienes el comprobante y la carta a la mano en tu celular.',
  kw=['que llevo','que llevar','llevo','llevar','documentos','papeles','requisitos','que necesito','identificacion'],
  next=['reclamar_pasos','sin_ticket','app_reclamar']),
 dict(id='vencen', legal=False, dynamic=True, title='Tus garantías por vencer',
  body='',
  kw=['por vencer','vencen','vence','vencer','vencida','vencidas','mis garantias','mis productos','cuanto le queda','cuanto me queda','vigente','vigentes'],
  next=['app_avisos','reclamar_pasos','app_confirmar']),
 dict(id='app_escanear', legal=False, title='Escanear un ticket',
  body='Toca "Escanear un ticket" en el inicio y toma una foto clara del comprobante (también puedes subir un PDF). En Premium, la IA lee producto, tienda, fecha, precio y plazo de garantía. Si el plazo no aparece escrito, no lo inventa: te pide confirmarlo. Revisa los datos antes de guardar. En el plan Free puedes capturarlos a mano.',
  kw=['escanear','escaneo','escaneo','foto','camara','subir ticket','registrar','agregar producto','capturar','cargar'],
  next=['app_confirmar','app_avisos','sin_ticket']),
 dict(id='app_avisos', legal=False, title='Avisos de vencimiento',
  body='Por defecto te avisamos 90, 30 y 7 días antes de que venza cada garantía confirmada. En Perfil > Configuración puedes activar también los avisos de 60, 15 y 1 día, o apagar los que no quieras.',
  kw=['avisos de vencimiento','cambiar los avisos','cambio los avisos','aviso','avisos','notificacion','notificaciones','recordatorio','recordatorios','alerta','alertas','me avisen','avisarme'],
  next=['app_devolucion','vencen','app_planes']),
 dict(id='app_devolucion', legal=False, title='Plazo de devolución',
  body='Si el ticket dice cuántos días tienes para devolver o cambiar el producto, la IA lo registra con el texto como evidencia; también puedes escribirlo tú en el producto. Garantix te avisa antes de que se cierre ese plazo y lo muestra en el inicio.',
  kw=['plazo de devolucion','dias para devolver','cambios y devoluciones','ventana de devolucion'],
  next=['devolucion','app_avisos','app_escanear']),
 dict(id='app_reclamar', legal=False, title='Reclamaciones en la app',
  body='Abre el producto y toca "Iniciar reclamación". Describe el problema y elige qué pides (reparación, cambio o devolución). Puedes adjuntar fotos como evidencia, anotar cada respuesta de la tienda, marcar el resultado y el monto recuperado, y descargar la carta en PDF para entregarla.',
  kw=['carta','pdf','expediente','iniciar reclamacion','reclamacion en la app','evidencia','evidencias','respuesta de la tienda'],
  next=['reclamar_pasos','que_llevar','profeco']),
 dict(id='app_planes', legal=False, title='Planes y precios',
  body='Free: hasta 5 productos y avisos básicos, sin costo. Premium: $49 MXN al mes o $399 MXN al año, con productos ilimitados, IA para leer tickets y asistente con IA. Familiar: $79 MXN al mes para hasta 5 personas. La primera vez tienes 7 días gratis. Cancelas desde las suscripciones de tu cuenta de App Store o Google Play y conservas Premium hasta el final del periodo pagado.',
  kw=['precio','precios','cuesta','cuanto cuesta','premium','plan','planes','suscripcion','pagar','cobro','cancelar','prueba gratis','gratis','free'],
  next=['app_familia','app_escanear','app_datos']),
 dict(id='app_familia', legal=False, title='Plan Familiar',
  body='Con el plan Familiar ($79 MXN al mes) el titular invita hasta 4 personas más desde Perfil > Plan Familiar, con el correo de su cuenta de Garantix. Cada persona tiene su propia cuenta privada: se comparte el plan, no los tickets ni los productos.',
  kw=['plan familiar','familia','familiar','invitar','compartir','esposa','esposo','hijos','pareja','miembros'],
  next=['app_planes','app_datos','app_avisos']),
 dict(id='app_datos', legal=False, title='Tus datos y tu privacidad',
  body='Solo tú puedes ver tus tickets y productos: se guardan en una carpeta privada ligada a tu cuenta. No usamos tus documentos para entrenar modelos de IA ni guardamos datos bancarios. En Perfil > Configuración puedes descargar todos tus datos o eliminar tu cuenta.',
  kw=['privacidad','privado','seguro mis datos','quien puede ver','mis datos','descargar mis datos','exportar','eliminar cuenta','borrar cuenta','borrar mis datos','seguridad'],
  next=['app_planes','app_familia','app_escanear']),
 dict(id='app_dinero', legal=False, title='Mi dinero',
  body='"Mi dinero" muestra el valor de lo que tienes protegido con garantía vigente y, aparte, el dinero que ya recuperaste en reclamaciones que tú marcaste como resueltas a tu favor. No mezclamos lo posible con lo real.',
  kw=['mi dinero','dinero','ahorro','ahorrado','recuperado','cuanto he ahorrado','valor protegido','finanzas'],
  next=['app_reclamar','vencen','app_planes']),
 dict(id='app_confirmar', legal=False, title='Garantía sin información verificable',
  body='Cuando el comprobante no dice el plazo de garantía, Garantix no lo supone. Revisa la póliza o la página del fabricante y escribe la duración en el detalle del producto: así se activan los avisos. Por ley, la garantía no puede ser menor a 90 días (LFPC art. 77).',
  kw=['verificable','no verificable','confirmar','sin informacion','por que dice','no aparece la garantia','sin confirmar'],
  next=['minimo','app_avisos','escrito']),
]

START = ['minimo','remedios','profeco','sin_ticket','devolucion','compras_linea','vencen','app_escanear','app_planes']

FALLBACKS = [
 'No estoy seguro de haber entendido. ¿Me lo cuentas con otras palabras? Por ejemplo: qué compraste, qué le pasó y qué quieres lograr.',
 'Esa pregunta no la tengo en mi base. Puedo ayudarte con garantías, devoluciones, compras en línea, reclamaciones, Profeco y el uso de Garantix. Elige un tema abajo o escríbelo de otra forma.',
 'Todavía no sé responder eso sin la IA. Prueba con una pregunta más concreta, como "mi licuadora no prende" o "¿cuánto le queda a mi laptop?", o toca uno de estos temas.',
]
GREETING = '¡Hola! Soy el asistente de Garantix. Puedo explicarte tus derechos como consumidor, decirte cuánto le queda a tus garantías y ayudarte a reclamar. ¿En qué te ayudo?'
THANKS = '¡Con gusto! Si necesitas algo más sobre tus garantías o una reclamación, aquí estoy.'
DISCLAIMER = 'Información general, no asesoría legal. Fuente: LFPC.'

ids = {t['id'] for t in T}
for t in T:
    assert set(t['next']) <= ids, t['id']
    t['kw'] = sorted({norm(k) for k in t['kw']})
assert set(Q) == ids, set(Q) ^ ids
assert set(START) <= ids

def dart_str(s): return "'" + s.replace('\\','\\\\').replace("'","\\'").replace('$','\\$').replace('\n','\\n') + "'"

def gen_dart():
    o = ["// GENERADO por scripts/assistant_kb.py — no editar a mano.",
         "// Base de conocimiento del asistente en modo sin IA.",
         "// Contenido informativo, no asesoría legal. Fuente legal: LFPC",
         "// (https://www.diputados.gob.mx/LeyesBiblio/pdf/LFPC.pdf).",
         "library;", "", "class KbTopic {",
         "  const KbTopic(this.id, this.title, this.body, this.keywords, this.next, {this.legal = false, this.dynamic = false});",
         "  final String id;", "  final String title;", "  final String body;", "  final List<String> keywords;", "  final List<String> next;", "  final bool legal;", "  final bool dynamic;", "}", "",
         "const kbTopics = <KbTopic>["]
    for t in T:
        o.append(f"  KbTopic({dart_str(t['id'])}, {dart_str(t['title'])}, {dart_str(t['body'])}, [{', '.join(dart_str(k) for k in t['kw'])}], [{', '.join(dart_str(k) for k in t['next'])}]{', legal: true' if t.get('legal') else ''}{', dynamic: true' if t.get('dynamic') else ''}),")
    o.append("];\n")
    o.append("/// Pregunta de ejemplo de cada tema (botones de sugerencia).")
    o.append("const kbQuestions = <String, String>{")
    for k,v in Q.items(): o.append(f"  {dart_str(k)}: {dart_str(v)},")
    o.append("};\n")
    o.append(f"const kbStart = <String>[{', '.join(dart_str(k) for k in START)}];\n")
    o.append(f"const kbFallbacks = <String>[{', '.join(dart_str(k) for k in FALLBACKS)}];\n")
    o.append(f"const kbGreeting = {dart_str(GREETING)};\n")
    o.append(f"const kbThanks = {dart_str(THANKS)};\n")
    o.append(f"const kbDisclaimer = {dart_str(DISCLAIMER)};")
    return '\n'.join(o) + '\n'

def gen_js():
    data = dict(topics=[{k:v for k,v in t.items()} for t in T], questions=Q, start=START, fallbacks=FALLBACKS, greeting=GREETING, thanks=THANKS, disclaimer=DISCLAIMER)
    return '/* GENERADO por scripts/assistant_kb.py */ const KB = ' + json.dumps(data, ensure_ascii=False, separators=(',',':')) + ';'

if __name__ == '__main__':
    root = sys.argv[1]
    open(f'{root}/app/lib/domain/assistant_kb.dart','w').write(gen_dart())
    js = gen_js()
    p = f'{root}/prototype/index.html'
    h = open(p).read()
    start, end = '/*KB-START*/', '/*KB-END*/'
    if start in h:
        a = h.index(start) + len(start); b = h.index(end)
        h = h[:a] + js + h[b:]
        open(p,'w').write(h)
    else:
        print('marcador KB no encontrado en el prototipo', file=sys.stderr)
    print('ok', len(T), 'temas')
