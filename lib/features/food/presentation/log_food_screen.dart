import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';

// Static in v1: tapping one pre-fills a text log (spec).
const _ideas = [
  ('Paneer bhurji', 'food_paneer', 'paneer bhurji, 150g paneer, 2 rotis'),
  ('Dal and rice', 'food_dal', '1 katori dal, 1 katori rice'),
  ('Grilled salmon', 'food_salmon', 'grilled salmon 150g with vegetables'),
  ('Egg breakfast', 'food_eggs', '3 eggs scrambled, 2 slices toast'),
  ('Buddha bowl', 'food_buddha_bowl', 'buddha bowl with chickpeas and quinoa'),
  ('Protein smoothie', 'food_smoothie', 'banana protein smoothie with milk'),
];

/// Layout placeholder: camera, analysis and saving arrive with the Food feature.
class LogFoodScreen extends StatefulWidget {
  const LogFoodScreen({super.key});

  @override
  State<LogFoodScreen> createState() => _LogFoodScreenState();
}

class _LogFoodScreenState extends State<LogFoodScreen> {
  final _note = TextEditingController();
  bool _photoMode = true;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Q.bg,
        title: Text('Log food', style: text.titleLarge),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          GlassSegmentedControl<bool>(
            semanticLabel: 'Meal input',
            look: GlassLook.glossy,
            gap: 6,
            options: const [GlassOption(true, 'Photo + note'), GlassOption(false, 'Text only')],
            selected: _photoMode,
            onChanged: (v) => setState(() => _photoMode = v),
          ),
          const SizedBox(height: 16),
          if (_photoMode) ...[
            SurfaceCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.photo_camera_outlined, size: 40, color: Q.lavender),
                  const SizedBox(height: 8),
                  Text('Add a photo of your meal', style: text.titleMedium),
                  const SizedBox(height: 16),
                  const Row(children: [
                    Expanded(child: OutlinedButton(onPressed: null, child: Text('Camera'))),
                    SizedBox(width: 12),
                    Expanded(child: OutlinedButton(onPressed: null, child: Text('Gallery'))),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          FocusPulse(child: TextField(
            controller: _note,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: _photoMode ? 'Add a note (optional)' : 'What did you eat?',
              hintText: 'Things the camera can\'t see, like "extra ghee" or "2 rotis"',
            ),
          )),
          const SectionTitle('AI estimate'),
          const EmptyNote(
            icon: Icons.restaurant_menu,
            title: 'Your estimate appears here',
            body: 'Items, calories, protein, carbs and fat. Estimates only, and you can edit every value.',
          ),
          const SectionTitle('High-protein ideas'),
          SizedBox(
            height: 150,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _ideas.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => PhotoCard(
                asset: _ideas[i].$2,
                title: _ideas[i].$1,
                width: 150,
                height: 150,
                semanticLabel: 'Use idea: ${_ideas[i].$1}',
                onTap: () => setState(() {
                  _photoMode = false;
                  _note.text = _ideas[i].$3;
                }),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Row(children: [
            Expanded(child: OutlinedButton(onPressed: null, child: Text('Re-analyse'))),
            SizedBox(width: 12),
            Expanded(child: FilledButton(onPressed: null, child: Text('Save'))),
          ]),
        ],
      ),
    );
  }
}
