import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';

/// Layout placeholder: parsing, voice input and templates arrive with the Workout feature.
class LogWorkoutScreen extends StatefulWidget {
  const LogWorkoutScreen({super.key});

  @override
  State<LogWorkoutScreen> createState() => _LogWorkoutScreenState();
}

class _LogWorkoutScreenState extends State<LogWorkoutScreen> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          PhotoHeader(
            asset: 'hero_deadlift',
            height: 220,
            trailing: IconButton.filledTonal(
              tooltip: 'Close',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.close),
              onPressed: () => context.pop(),
            ),
            child: Semantics(header: true, child: Text('What did you do?', style: text.headlineLarge)),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.paddingOf(context).bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FocusPulse(child: TextField(
                  controller: _text,
                  minLines: 5,
                  maxLines: 8,
                  textCapitalization: TextCapitalization.sentences,
                  style: text.bodyLarge,
                  decoration: const InputDecoration(
                    labelText: 'Describe your workout',
                    hintText: 'bench 3x8 at 62.5, incline db 3x10 with 20s, then ran 5k in 28 min',
                    alignLabelWithHint: true,
                  ),
                )),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final c in ['Repeat last', 'Templates', 'Gym', 'Run'])
                            ActionChip(label: Text(c), onPressed: null),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    IconButton.filled(
                      tooltip: 'Speak your workout',
                      constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
                      style: IconButton.styleFrom(backgroundColor: Q.raised, foregroundColor: Q.lavender),
                      icon: const Icon(Icons.mic, size: 28),
                      onPressed: null,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const FilledButton(onPressed: null, child: Text('Fill it in for me')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
