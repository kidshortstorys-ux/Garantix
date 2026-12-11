import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../data/backend.dart';
import '../../domain/assistant.dart';
import '../widgets/common.dart';

/// 11. Asistente de inteligencia artificial.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _msgs = <ChatTurn>[];
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final question = text.trim();
    if (question.isEmpty || _busy) return;
    final s = AppScope.read(context);
    final history = List<ChatTurn>.of(_msgs);
    setState(() {
      _msgs.add(ChatTurn(true, question));
      _busy = true;
    });
    _ctrl.clear();
    _toBottom();
    AssistantReply reply;
    try {
      // Premium + backend configurado → IA en servidor; si no, base local.
      reply = s.plan.isPremium && s.ai.isConfigured
          ? await s.ai.ask(question, history: history)
          : localReply(question, s.products, history: history);
      if (reply.text.trim().isEmpty) {
        reply = localReply(question, s.products, history: history);
      }
    } on AiUnavailable catch (e) {
      final local = localReply(question, s.products, history: history);
      reply = AssistantReply(
        '${e.message}\n\n${local.text}',
        suggestions: local.suggestions,
      );
    }
    if (!mounted) return;
    setState(() {
      _msgs.add(ChatTurn(false, reply.text, suggestions: reply.suggestions));
      _busy = false;
    });
    _toBottom();
  }

  /// Baja hasta el último mensaje. Se repite porque la lista calcula su
  /// tamaño real mientras dibuja los mensajes largos.
  Future<void> _toBottom() async {
    for (var i = 0; i < 3; i++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      if ((_scroll.offset - max).abs() < 1) return;
      await _scroll.animateTo(
        max,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Widget _chips(List<String> qs) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final q in qs)
        ActionChip(label: Text(q), onPressed: _busy ? null : () => _send(q)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final ai = s.plan.isPremium && s.ai.isConfigured;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Asistente'),
        actions: [
          if (_msgs.isNotEmpty)
            IconButton(
              tooltip: 'Nueva conversación',
              onPressed: _busy ? null : () => setState(_msgs.clear),
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const GxLogo(size: 36),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            ai
                                ? 'Respondo con base en tus comprobantes y la LFPC. Si un dato no es verificable, te lo diré y te pediré confirmarlo.'
                                : 'Modo base de conocimiento (sin IA): respuestas sobre la LFPC y tus garantías registradas. La IA conversacional es parte de Premium.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_msgs.isEmpty) ...[
                  Text(
                    'Prueba con una de estas preguntas o escribe la tuya:',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  _chips(starterQuestions),
                ],
                for (final (i, m) in _msgs.indexed) ...[
                  Align(
                    alignment: m.fromUser
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 320),
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: m.fromUser ? GxColors.brandGradient : null,
                        color: m.fromUser
                            ? null
                            : Theme.of(context).cardTheme.color,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: SelectableText(
                        m.text,
                        style: TextStyle(
                          color: m.fromUser ? Colors.white : null,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                  if (!m.fromUser &&
                      i == _msgs.length - 1 &&
                      m.suggestions.isNotEmpty &&
                      !_busy)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 8),
                      child: _chips(m.suggestions),
                    ),
                ],
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: LinearProgressIndicator(),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: const InputDecoration(
                        hintText: 'Escribe tu pregunta…',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Enviar',
                    onPressed: () => _send(_ctrl.text),
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
