import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../data/backend.dart';
import '../../domain/consumer_rights.dart';
import '../widgets/common.dart';

/// 11. Asistente de inteligencia artificial.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _msgs = <(bool, String)>[];
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false;

  static const _suggestions = [
    '¿Cuánto dura como mínimo una garantía en México?',
    'Mi producto falla, ¿qué puedo pedir?',
    '¿Qué hago si la tienda se niega?',
  ];

  Future<void> _send(String text) async {
    if (text.trim().isEmpty || _busy) return;
    final s = AppScope.read(context);
    setState(() {
      _msgs.add((true, text.trim()));
      _busy = true;
    });
    _ctrl.clear();
    String answer;
    try {
      // Premium + backend configurado → IA en servidor; si no, base local.
      answer = s.plan.isPremium && s.ai.isConfigured
          ? await s.ai.ask(text)
          : localAnswer(text, s.products);
    } on AiUnavailable catch (e) {
      answer = '${e.message}\n\n${localAnswer(text, s.products)}';
    }
    if (!mounted) return;
    setState(() {
      _msgs.add((false, answer));
      _busy = false;
    });
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (_scroll.hasClients) {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final ai = s.plan.isPremium && s.ai.isConfigured;
    return Scaffold(
      appBar: AppBar(title: const Text('Asistente')),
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
                if (_msgs.isEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final q in _suggestions)
                        ActionChip(label: Text(q), onPressed: () => _send(q)),
                    ],
                  ),
                for (final (mine, text) in _msgs)
                  Align(
                    alignment: mine
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 320),
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: mine ? GxColors.brandGradient : null,
                        color: mine ? null : Theme.of(context).cardTheme.color,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        text,
                        style: TextStyle(
                          color: mine ? Colors.white : null,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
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
