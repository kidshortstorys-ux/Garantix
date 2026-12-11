// GENERADO por scripts/assistant_kb.py — no editar a mano.
// Base de conocimiento del asistente en modo sin IA.
// Contenido informativo, no asesoría legal. Fuente legal: LFPC
// (https://www.diputados.gob.mx/LeyesBiblio/pdf/LFPC.pdf).
library;

class KbTopic {
  const KbTopic(this.id, this.title, this.body, this.keywords, this.next, {this.legal = false, this.dynamic = false});
  final String id;
  final String title;
  final String body;
  final List<String> keywords;
  final List<String> next;
  final bool legal;
  final bool dynamic;
}

const kbTopics = <KbTopic>[
  KbTopic('minimo', 'Plazo mínimo de garantía', 'La LFPC (art. 77) establece que la garantía no puede ser menor a 90 días desde que recibes el producto. Si la tienda o el fabricante ofrecen un plazo mayor, aplica el plazo ofrecido. El plazo exacto de tu producto está en su póliza o en tu comprobante.', ['90 dias', 'cuanto dura', 'cuanto tiempo dura', 'dura la garantia', 'duracion', 'minima', 'minimo', 'plazo de garantia', 'tiempo de garantia'], ['remedios', 'escrito', 'app_confirmar'], legal: true),
  KbTopic('escrito', 'La garantía debe constar por escrito', 'La garantía debe estar por escrito y en español, y decir qué cubre, cuánto dura, sus condiciones y dónde hacerla válida. Pide siempre la póliza al comprar y guárdala junto con tu comprobante; en Garantix puedes guardar ambos.', ['cobertura', 'condiciones', 'escrito', 'espanol', 'poliza', 'por escrito', 'que cubre'], ['sin_ticket', 'minimo', 'app_escanear'], legal: true),
  KbTopic('remedios', 'Reparación, reposición o devolución', 'Si el producto tiene un defecto de fabricación o no cumple con lo que te ofrecieron, puedes pedir que lo reparen, que te lo cambien por otro o que te devuelvan lo que pagaste, según el caso (LFPC art. 92). Describe la falla por escrito y conserva evidencia (fotos o video).', ['cambiar', 'cambio', 'defecto', 'descompuesto', 'descompuso', 'falla', 'fallo', 'mis derechos', 'no enciende', 'no funciona', 'no prende', 'que puedo pedir', 'reembolso', 'reparacion', 'reparar', 'reposicion', 'roto', 'se rompio'], ['reclamar_pasos', 'bonificacion', 'reparacion_tiempo'], legal: true),
  KbTopic('bonificacion', 'Bonificación', 'Cuando procede la reparación, la reposición o la devolución por un defecto, además tienes derecho a una bonificación que no puede ser menor al 20% del precio que pagaste (LFPC art. 92 Ter).', ['20', 'bonificacion', 'compensacion', 'compensar', 'indemnizacion', 'me deben dar', 'me deben pagar', 'porcentaje'], ['remedios', 'profeco', 'app_reclamar'], legal: true),
  KbTopic('reparacion_tiempo', 'Tiempo de reparación', 'El tiempo que el producto pasa en reparación bajo garantía no cuenta dentro del plazo de la garantía (LFPC art. 81). Pide un comprobante de recepción con la fecha y la falla descrita. Si la reparación se alarga sin explicación o el producto vuelve a fallar, puedes pedir orientación a Profeco.', ['cuanto tiempo', 'dias habiles', 'en reparacion', 'reparando', 'se tardan', 'servicio tecnico', 'taller', 'tarda', 'tardan', 'tardar'], ['profeco', 'que_llevar', 'remedios'], legal: true),
  KbTopic('profeco', 'Si el comercio se niega', 'Puedes presentar una queja ante la Procuraduría Federal del Consumidor (Profeco): en línea, en una de sus oficinas o por el Teléfono del Consumidor, 55 5568 8722 (CDMX) y 800 468 8722 (resto del país). Para algunos proveedores también existe Concilianet, su servicio de conciliación en línea. Lleva tu comprobante, la póliza y la evidencia del problema.', ['abogado', 'concilianet', 'demanda', 'denuncia', 'no me hacen caso', 'no me quieren', 'no quieren', 'no responden', 'profeco', 'queja', 'quejarme', 'rechazaron', 'rechazo', 'se niega', 'se niegan'], ['que_llevar', 'reclamar_pasos', 'app_reclamar'], legal: true),
  KbTopic('sin_ticket', 'Si perdiste el ticket', 'Sin ticket la reclamación es más difícil, pero otras pruebas de compra pueden ayudarte: la factura electrónica (CFDI) en el portal del SAT, el estado de cuenta de tu tarjeta, el correo de confirmación de la compra o la póliza sellada por la tienda. Pregunta en la tienda qué aceptan y, si se niegan, pide orientación a Profeco. Para la próxima, escanea el ticket en Garantix en cuanto compres: los tickets térmicos se borran con el tiempo.', ['borrado', 'comprobante perdido', 'no tengo el ticket', 'no tengo factura', 'no tengo ticket', 'perdi', 'perdido', 'se borro', 'sin factura', 'sin ticket', 'ticket borrado'], ['app_escanear', 'profeco', 'escrito']),
  KbTopic('devolucion', 'Devolver un producto sin defecto', 'Si el producto no tiene ningún defecto y solo quieres devolverlo (no te gustó, no te quedó, te arrepentiste), depende de la política de devoluciones de la tienda: suele venir en el ticket o en su sitio web, con un plazo en días. Revísala pronto. Si registras ese plazo en Garantix, te avisamos antes de que se cierre.', ['arrepenti', 'cambio de talla', 'devolucion', 'devolver', 'me arrepenti', 'no me gusto', 'no me quedo', 'regresar', 'talla'], ['app_devolucion', 'compras_linea', 'remedios']),
  KbTopic('compras_linea', 'Compras por internet', 'Las compras en línea también tienen garantía. En ventas a domicilio, por correo o por teléfono, la LFPC (art. 56) da 5 días hábiles desde que recibes el producto para cancelar la compra sin responsabilidad; si eso aplica a tu compra por internet depende del caso, así que revisa también la política de devoluciones del sitio o del vendedor. Guarda el correo de confirmación y la factura: sirven como comprobante.', ['amazon', 'en linea', 'envio', 'internet', 'llego danado', 'me llego', 'mercado libre', 'mercadolibre', 'online', 'pagina web', 'paqueteria', 'sitio web', 'tienda en linea'], ['devolucion', 'sin_ticket', 'profeco'], legal: true),
  KbTopic('garantia_extendida', 'Garantía extendida', 'La garantía extendida es un servicio adicional que se paga aparte; no sustituye la garantía que ya tienes por ley y por el fabricante. Antes de comprarla revisa qué cubre, quién la da (la tienda o una aseguradora), desde cuándo empieza y qué exclusiones tiene. Si la compras, guarda su contrato en Garantix junto con el producto.', ['aseguradora', 'conviene comprar', 'extendida', 'garantia extendida', 'plan de proteccion', 'proteccion adicional'], ['minimo', 'escrito', 'app_escanear']),
  KbTopic('usado', 'Productos usados, reacondicionados o de exhibición', 'Antes de comprar un producto usado, reacondicionado o de exhibición, pide por escrito si tiene garantía, cuánto dura y quién la da. Que el comprobante diga claramente su condición te protege si después hay un problema. Registra esa garantía en Garantix con su evidencia.', ['exhibicion', 'open box', 'reacondicionado', 'reacondicionados', 'segunda mano', 'seminuevo', 'usado', 'usados'], ['escrito', 'minimo', 'app_escanear']),
  KbTopic('reclamar_pasos', 'Cómo reclamar paso a paso', '1. Revisa que la garantía siga vigente y qué cubre.\n2. Reúne tu comprobante, la póliza y fotos o video de la falla.\n3. Acude a la tienda o al centro de servicio que indica la póliza y pide por escrito la reparación, el cambio o la devolución.\n4. Pide un comprobante de recepción con fecha.\n5. Anota cada respuesta. Si se niegan, acude a Profeco.\nEn Garantix puedes llevar todo esto en una reclamación y generar la carta en PDF.', ['como reclamar', 'como reclamo', 'hacer valer', 'hacer valida', 'paso a paso', 'reclamacion', 'reclamar', 'reclamo'], ['que_llevar', 'app_reclamar', 'profeco']),
  KbTopic('que_llevar', 'Qué llevar para reclamar', 'Lleva el comprobante de compra (ticket o factura), la póliza de garantía, el producto con sus accesorios si es posible, fotos o video de la falla y una identificación. Si ya reclamaste antes, lleva también los comprobantes de recepción. En Garantix tienes el comprobante y la carta a la mano en tu celular.', ['documentos', 'identificacion', 'llevar', 'llevo', 'papeles', 'que llevar', 'que llevo', 'que necesito', 'requisitos'], ['reclamar_pasos', 'sin_ticket', 'app_reclamar']),
  KbTopic('vencen', 'Tus garantías por vencer', '', ['cuanto le queda', 'cuanto me queda', 'mis garantias', 'mis productos', 'por vencer', 'vence', 'vencen', 'vencer', 'vencida', 'vencidas', 'vigente', 'vigentes'], ['app_avisos', 'reclamar_pasos', 'app_confirmar'], dynamic: true),
  KbTopic('app_escanear', 'Escanear un ticket', 'Toca "Escanear un ticket" en el inicio y toma una foto clara del comprobante (también puedes subir un PDF). En Premium, la IA lee producto, tienda, fecha, precio y plazo de garantía. Si el plazo no aparece escrito, no lo inventa: te pide confirmarlo. Revisa los datos antes de guardar. En el plan Free puedes capturarlos a mano.', ['agregar producto', 'camara', 'capturar', 'cargar', 'escanear', 'escaneo', 'foto', 'registrar', 'subir ticket'], ['app_confirmar', 'app_avisos', 'sin_ticket']),
  KbTopic('app_avisos', 'Avisos de vencimiento', 'Por defecto te avisamos 90, 30 y 7 días antes de que venza cada garantía confirmada. En Perfil > Configuración puedes activar también los avisos de 60, 15 y 1 día, o apagar los que no quieras.', ['alerta', 'alertas', 'avisarme', 'aviso', 'avisos', 'avisos de vencimiento', 'cambiar los avisos', 'cambio los avisos', 'me avisen', 'notificacion', 'notificaciones', 'recordatorio', 'recordatorios'], ['app_devolucion', 'vencen', 'app_planes']),
  KbTopic('app_devolucion', 'Plazo de devolución', 'Si el ticket dice cuántos días tienes para devolver o cambiar el producto, la IA lo registra con el texto como evidencia; también puedes escribirlo tú en el producto. Garantix te avisa antes de que se cierre ese plazo y lo muestra en el inicio.', ['cambios y devoluciones', 'dias para devolver', 'plazo de devolucion', 'ventana de devolucion'], ['devolucion', 'app_avisos', 'app_escanear']),
  KbTopic('app_reclamar', 'Reclamaciones en la app', 'Abre el producto y toca "Iniciar reclamación". Describe el problema y elige qué pides (reparación, cambio o devolución). Puedes adjuntar fotos como evidencia, anotar cada respuesta de la tienda, marcar el resultado y el monto recuperado, y descargar la carta en PDF para entregarla.', ['carta', 'evidencia', 'evidencias', 'expediente', 'iniciar reclamacion', 'pdf', 'reclamacion en la app', 'respuesta de la tienda'], ['reclamar_pasos', 'que_llevar', 'profeco']),
  KbTopic('app_planes', 'Planes y precios', 'Free: hasta 5 productos y avisos básicos, sin costo. Premium: \$49 MXN al mes o \$399 MXN al año, con productos ilimitados, IA para leer tickets y asistente con IA. Familiar: \$79 MXN al mes para hasta 5 personas. La primera vez tienes 7 días gratis. Cancelas desde las suscripciones de tu cuenta de App Store o Google Play y conservas Premium hasta el final del periodo pagado.', ['cancelar', 'cobro', 'cuanto cuesta', 'cuesta', 'free', 'gratis', 'pagar', 'plan', 'planes', 'precio', 'precios', 'premium', 'prueba gratis', 'suscripcion'], ['app_familia', 'app_escanear', 'app_datos']),
  KbTopic('app_familia', 'Plan Familiar', 'Con el plan Familiar (\$79 MXN al mes) el titular invita hasta 4 personas más desde Perfil > Plan Familiar, con el correo de su cuenta de Garantix. Cada persona tiene su propia cuenta privada: se comparte el plan, no los tickets ni los productos.', ['compartir', 'esposa', 'esposo', 'familia', 'familiar', 'hijos', 'invitar', 'miembros', 'pareja', 'plan familiar'], ['app_planes', 'app_datos', 'app_avisos']),
  KbTopic('app_datos', 'Tus datos y tu privacidad', 'Solo tú puedes ver tus tickets y productos: se guardan en una carpeta privada ligada a tu cuenta. No usamos tus documentos para entrenar modelos de IA ni guardamos datos bancarios. En Perfil > Configuración puedes descargar todos tus datos o eliminar tu cuenta.', ['borrar cuenta', 'borrar mis datos', 'descargar mis datos', 'eliminar cuenta', 'exportar', 'mis datos', 'privacidad', 'privado', 'quien puede ver', 'seguridad', 'seguro mis datos'], ['app_planes', 'app_familia', 'app_escanear']),
  KbTopic('app_dinero', 'Mi dinero', '"Mi dinero" muestra el valor de lo que tienes protegido con garantía vigente y, aparte, el dinero que ya recuperaste en reclamaciones que tú marcaste como resueltas a tu favor. No mezclamos lo posible con lo real.', ['ahorrado', 'ahorro', 'cuanto he ahorrado', 'dinero', 'finanzas', 'mi dinero', 'recuperado', 'valor protegido'], ['app_reclamar', 'vencen', 'app_planes']),
  KbTopic('app_confirmar', 'Garantía sin información verificable', 'Cuando el comprobante no dice el plazo de garantía, Garantix no lo supone. Revisa la póliza o la página del fabricante y escribe la duración en el detalle del producto: así se activan los avisos. Por ley, la garantía no puede ser menor a 90 días (LFPC art. 77).', ['confirmar', 'no aparece la garantia', 'no verificable', 'por que dice', 'sin confirmar', 'sin informacion', 'verificable'], ['minimo', 'app_avisos', 'escrito']),
];

/// Pregunta de ejemplo de cada tema (botones de sugerencia).
const kbQuestions = <String, String>{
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
};

const kbStart = <String>['minimo', 'remedios', 'profeco', 'sin_ticket', 'devolucion', 'compras_linea', 'vencen', 'app_escanear', 'app_planes'];

const kbFallbacks = <String>['No estoy seguro de haber entendido. ¿Me lo cuentas con otras palabras? Por ejemplo: qué compraste, qué le pasó y qué quieres lograr.', 'Esa pregunta no la tengo en mi base. Puedo ayudarte con garantías, devoluciones, compras en línea, reclamaciones, Profeco y el uso de Garantix. Elige un tema abajo o escríbelo de otra forma.', 'Todavía no sé responder eso sin la IA. Prueba con una pregunta más concreta, como "mi licuadora no prende" o "¿cuánto le queda a mi laptop?", o toca uno de estos temas.'];

const kbGreeting = '¡Hola! Soy el asistente de Garantix. Puedo explicarte tus derechos como consumidor, decirte cuánto le queda a tus garantías y ayudarte a reclamar. ¿En qué te ayudo?';

const kbThanks = '¡Con gusto! Si necesitas algo más sobre tus garantías o una reclamación, aquí estoy.';

const kbDisclaimer = 'Información general, no asesoría legal. Fuente: LFPC.';
