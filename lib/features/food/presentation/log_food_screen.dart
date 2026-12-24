import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../pro/presentation/pro_promo.dart';
import '../../pro/presentation/pro_screen.dart';
import '../../../core/dictation.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/voice_vocab.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../../core/widgets/loaders.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/data/auth_repository.dart';
import '../data/food_repository.dart';
import '../domain/meal.dart';

// Static in v1: tapping one pre-fills a text log (spec).
const _ideas = [
  ('Paneer bhurji', 'food_paneer', 'paneer bhurji, 150g paneer, 2 rotis'),
  ('Dal and rice', 'food_dal', '1 katori dal, 1 katori rice'),
  ('Grilled salmon', 'food_salmon', 'grilled salmon 150g with vegetables'),
  ('Egg breakfast', 'food_eggs', '3 eggs scrambled, 2 slices toast'),
  ('Buddha bowl', 'food_buddha_bowl', 'buddha bowl with chickpeas and quinoa'),
  ('Protein smoothie', 'food_smoothie', 'banana protein smoothie with milk'),
];

enum _Stage { input, analyzing, review }

// Rotate under the active step (D-079). About the food, never about eating less.
const _mealPhrases = [
  'Spotting what\'s on the plate…',
  'Eyeballing the portions…',
  'Checking for hidden oil…',
  'Counting the protein…',
  'Adding up the macros…',
];

String _n0(double v) => v.round().toString();
String _g(double v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

class LogFoodScreen extends ConsumerStatefulWidget {
  const LogFoodScreen({super.key});

  @override
  ConsumerState<LogFoodScreen> createState() => _LogFoodScreenState();
}

class _LogFoodScreenState extends ConsumerState<LogFoodScreen> {
  final _note = TextEditingController();
  final _mealId = newUuid(); // the photo path needs it before the meal exists
  bool _photoMode = true;
  _Stage _stage = _Stage.input;
  Uint8List? _photo;
  // _remote: an object exists in storage (until deleted). _uploaded: the current photo was uploaded and analysed.
  bool _remote = false, _uploaded = false, _saved = false, _saving = false;
  List<FoodItem> _items = [];
  List<String> _assumptions = [];
  AiMeal? _ai;
  String? _error;
  bool _analyseFailed = false, _listening = false, _leaving = false;
  int _step = 0; // StepLoader: 0 send, 1 analyse, 2 all done
  bool _sendPhoto = false;

  // Captured while mounted: dispose and late callbacks must not touch `ref`.
  late final FoodRepository _repo;
  late final String _uid;
  late final String _path;
  late final Dictation _mic;
  final _vocab = VoiceVocab(commonFoods, fuzzy: false); // food: best guess only (D-076)

  @override
  void initState() {
    super.initState();
    _repo = ref.read(foodRepositoryProvider);
    _uid = ref.read(authSessionProvider).value?.user.id ?? ''; // the router only reaches this screen signed in
    _path = '$_uid/$_mealId.jpg';
    _mic = Dictation(
      vocab: _vocab,
      onText: (t) {
        if (!mounted) return;
        final v = t.length > 500 ? t.substring(0, 500) : t; // the note's limit
        _note.value = TextEditingValue(
          text: v,
          selection: TextSelection.collapsed(offset: v.length),
        );
        setState(() {});
      },
      onActive: (on) {
        if (mounted) setState(() => _listening = on);
      },
      onFail: (m) {
        if (mounted) setState(() => _error = m);
      },
    );
    _loadFoods();
  }

  // The user's own foods help the recogniser's best guess. A nicety: voice works without it.
  Future<void> _loadFoods() async {
    try {
      final meals = await _repo.recent(_uid, limit: 30);
      _vocab.add([for (final m in meals) for (final i in m.items) i.name]);
    } catch (_) {}
  }

  bool get _dirty => _photo != null || _note.text.trim().isNotEmpty || _items.isNotEmpty;

  Future<void> _toggleMic() async {
    if (_mic.active) return _mic.stop();
    setState(() => _error = null);
    await _mic.start(_note.text);
  }

  Future<void> _leave() async {
    if (_saving) return;
    if (_dirty) {
      final ok = await showGlassConfirm(
        context,
        title: 'Discard this meal?',
        message: "What you've added so far won't be saved.",
        confirmLabel: 'Discard',
        cancelLabel: 'Keep logging',
        icon: Icons.delete_outline,
        danger: true,
      );
      if (!ok || !mounted) return;
    }
    _leaving = true;
    await _mic.stop();
    if (mounted) context.pop();
  }

  bool get _canAnalyse => _photoMode ? _photo != null : _note.text.trim().isNotEmpty;
  bool get _itemsValid => _items.isNotEmpty && _items.every((i) => i.grams > 0 && i.name.trim().isNotEmpty);

  @override
  void dispose() {
    _discardPhoto();
    _mic.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Q-008: a photo that was uploaded but never saved is removed again.
  void _discardPhoto() {
    if (_remote && !_saved) {
      _remote = false;
      _uploaded = false;
      _repo.deletePhoto(_path).catchError((_) {});
    }
  }

  Future<void> _pick(bool camera) async {
    try {
      final bytes = await ref.read(photoPickerProvider)(camera: camera);
      if (bytes == null || !mounted) return;
      setState(() {
        _photo = bytes;
        _uploaded = false;
        _error = null;
        _analyseFailed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = "We couldn't open the ${camera ? 'camera' : 'gallery'}. Check the app's permissions and try again.");
      }
    }
  }

  Future<void> _analyse() async {
    if (_stage == _Stage.analyzing) return;
    await _mic.stop();
    if (!mounted) return;
    final usePhoto = _photoMode && _photo != null;
    setState(() {
      _stage = _Stage.analyzing;
      _error = null;
      _sendPhoto = usePhoto;
      _step = usePhoto && !_uploaded ? 0 : 1; // a note or an already-uploaded photo has nothing to send first
    });
    final repo = _repo;
    try {
      if (!usePhoto) {
        _discardPhoto(); // switched to text after an upload: that photo is not part of this meal
      } else if (!_uploaded) {
        await repo.uploadPhoto(_path, _photo!);
        _remote = true;
        _uploaded = true;
        if (!mounted) return _discardPhoto(); // left while uploading; dispose had nothing to clean
      }
      if (mounted) setState(() => _step = 1);
      final ai = await repo.analyze(photoPath: usePhoto ? _path : null, note: _note.text);
      if (!mounted) return;
      setState(() => _step = 2);
      await Future<void>.delayed(const Duration(milliseconds: 450)); // let the finished checklist register
      if (!mounted) return;
      setState(() {
        _ai = ai;
        _items = ai.items;
        _assumptions = ai.assumptions;
        _stage = _Stage.review;
      });
      showFreeLeftToast(context, ai.freeLeft, 'AI meal');
    } on FoodError catch (e) {
      _fail(e.message);
      if (e.proRequired && mounted) showProSheet(context, onManual: _manual);
    } catch (_) {
      _fail("We couldn't upload the photo. Check your connection and try again.");
    }
  }

  void _fail(String m) {
    if (mounted) {
      setState(() {
        _analyseFailed = true;
        _error = m;
        _stage = _items.isEmpty ? _Stage.input : _Stage.review;
      });
    }
  }

  /// The AI is down or said no: let the user type the meal in instead.
  void _manual() => setState(() {
    _error = null;
    _stage = _Stage.review;
  });

  Future<void> _edit(int? index) async {
    final start = index == null
        ? const FoodItem(name: '', grams: 100, kcal: 0, proteinG: 0, carbsG: 0, fatG: 0, edited: true)
        : _items[index];
    final r = await showGlassSheet<Object>(
      context,
      builder: (_) => ItemSheet(item: start, isNew: index == null),
    );
    if (!mounted) return;
    if (r == null) return; // dismissed
    setState(() {
      if (r is! FoodItem) {
        if (index != null) _items = [..._items]..removeAt(index); // 'delete'
      } else if (index == null) {
        _items = [..._items, r];
      } else {
        _items = [..._items]..[index] = r;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    _saved = true; // leaving mid-save must not delete the photo; reset below if it fails
    final container = ProviderScope.containerOf(context); // `ref` is unusable once the screen is gone
    final messenger = ScaffoldMessenger.of(context);
    setState(() {});
    try {
      final meal = Meal(id: _mealId, eatenAt: DateTime.now(), items: _items, note: _note.text, photoPath: _uploaded ? _path : null);
      await _repo.saveMeal(_uid, meal, _ai);
      container.invalidate(todayMealsProvider);
      container.invalidate(recentMealsProvider);
      _leaving = true;
      if (mounted) context.pop();
      showGlassToast(messenger, 'Meal saved');
    } catch (_) {
      _saved = false;
      if (!mounted) {
        _discardPhoto(); // left during the save and it failed: don't keep the photo
      } else {
        setState(() {
          _saving = false;
          _error = "We couldn't save this meal. Check your connection and try again.";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: _leaving || (!_dirty && !_saving),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        floatingActionButton: _stage == _Stage.input
            ? GlassFab(
                icon: Icons.mic_none,
                activeIcon: Icons.stop_rounded,
                tooltip: _listening ? 'Stop dictation' : 'Start dictation',
                active: _listening,
                onPressed: _toggleMic,
              )
            : null,
        body: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.zero,
          children: [
            PhotoHeader(
              asset: 'food_berries_wide',
              height: 200,
              leading: GlassIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: _leave),
              child: Semantics(header: true, child: Text('Log food', style: text.headlineLarge)),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 104 + MediaQuery.paddingOf(context).bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_stage != _Stage.review) ..._input(text),
                  if (_stage == _Stage.analyzing) ...[
                    const SizedBox(height: 24),
                    StepLoader(
                      title: 'Analysing your meal',
                      steps: [_sendPhoto ? 'Uploading your photo' : 'Sending your note', 'Estimating each item', 'Ready to review'],
                      step: _step,
                      phrases: _mealPhrases,
                    ),
                  ],
                  if (_stage == _Stage.review) ..._review(text),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Semantics(
                      liveRegion: true,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.error_outline, color: Q.error, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(_error!, style: text.bodyMedium?.copyWith(color: Q.error)),
                          ),
                        ],
                      ),
                    ),
                    if (_stage == _Stage.input && _items.isEmpty && _analyseFailed)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: GlassChip(label: 'Enter it by hand instead', icon: Icons.edit_outlined, onTap: _manual),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _input(TextTheme text) {
    final busy = _stage == _Stage.analyzing;
    return [
      GlassSegmentedControl<bool>(
        semanticLabel: 'Meal input',
        look: GlassLook.glossy,
        gap: 6,
        options: const [GlassOption(true, 'Photo + note'), GlassOption(false, 'Text only')],
        selected: _photoMode,
        onChanged: (v) {
          if (!busy) setState(() => _photoMode = v);
        },
      ),
      const SizedBox(height: 16),
      if (_photoMode) ...[
        GlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              if (_photo != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(Q.radiusSmall),
                  child: Image.memory(_photo!, height: 180, width: double.infinity, fit: BoxFit.cover, semanticLabel: 'Your meal photo'),
                )
              else ...[
                const Icon(Icons.photo_camera_outlined, size: 40, color: Q.lavender),
                const SizedBox(height: 8),
                Text('Add a photo of your meal', style: text.titleMedium),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: GlassButton(
                      icon: Icons.photo_camera_outlined,
                      label: _photo == null ? 'Camera' : 'Retake',
                      onPressed: busy ? null : () => _pick(true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GlassButton(icon: Icons.photo_library_outlined, label: 'Gallery', onPressed: busy ? null : () => _pick(false)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
      AnimatedSize(
        duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 220),
        curve: motionCurve,
        child: _listening
            ? Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Semantics(
                  liveRegion: true,
                  child: GlassCard(
                    highlight: true,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        const Icon(Icons.graphic_eq, color: Q.lavender),
                        const SizedBox(width: 12),
                        Expanded(child: Text("Listening. Pause whenever you like; tap stop when you're done.", style: text.bodyMedium)),
                      ],
                    ),
                  ),
                ),
              )
            : const SizedBox(width: double.infinity),
      ),
      FocusPulse(
        child: TextField(
          controller: _note,
          enabled: !busy,
          minLines: 2,
          maxLines: 4,
          maxLength: 500,
          onChanged: (_) => setState(() {}),
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.done,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: _photoMode ? 'Add a note (optional)' : 'What did you eat?',
            hintText: 'Portion, oil, what you skipped: anything the camera can\'t see.',
          ),
        ),
      ),
      if (_stage == _Stage.input) ...[
        const SizedBox(height: 16),
        GlossyButton(label: 'Analyse meal', onPressed: _canAnalyse ? _analyse : null),
        const SizedBox(height: 6),
        const AiUseNote(free: 'Uses 1 of your 3 free AI meals a week.'),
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
      ],
    ];
  }

  List<Widget> _review(TextTheme text) {
    final t = totalsOf(_items);
    return [
      Row(
        children: [
          Expanded(child: Text(_ai == null ? 'Your meal' : 'AI estimate', style: text.titleMedium)),
          if (_items.isNotEmpty) Text('Tap a row to edit', style: text.bodySmall?.copyWith(color: Q.textSecondary)),
        ],
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < _items.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _ItemRow(item: _items[i], onTap: () => _edit(i)),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: GlassChip(label: 'Add an item', icon: Icons.add, onTap: () => _edit(null)),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          MiniTile(icon: Icons.local_fire_department_outlined, label: 'kcal', value: _n0(t.kcal)),
          const SizedBox(width: 8),
          MiniTile(icon: Icons.fitness_center, label: 'protein', value: '${_n0(t.proteinG)} g'),
          const SizedBox(width: 8),
          MiniTile(icon: Icons.grain, label: 'carbs', value: '${_n0(t.carbsG)} g'),
          const SizedBox(width: 8),
          MiniTile(icon: Icons.opacity, label: 'fat', value: '${_n0(t.fatG)} g'),
        ],
      ),
      const SizedBox(height: 12),
      if (_ai != null)
        Text('Estimates only. Adjust if you know better.', style: text.bodySmall?.copyWith(color: Q.textSecondary)),
      for (final a in _assumptions) Text('• $a', style: text.bodySmall?.copyWith(color: Q.textSecondary)),
      if (!_itemsValid && _items.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Fix the items marked "Enter grams above 0" to save.', style: text.bodySmall?.copyWith(color: Q.error)),
        ),
      const SizedBox(height: 20),
      Row(
        children: [
          // Typed by hand (AI failed or no tries left): nothing to re-analyse.
          if (_ai != null) ...[
            Expanded(
              child: GlassButton(
                label: 'Re-analyse',
                onPressed: () async {
                  if (_saving) return;
                  if (_items.any((i) => i.edited)) {
                    final ok = await showGlassConfirm(
                      context,
                      title: 'Re-analyse this meal?',
                      message: 'Your edits and the items you added will be replaced.',
                      confirmLabel: 'Re-analyse',
                      cancelLabel: 'Keep my edits',
                      icon: Icons.refresh,
                    );
                    if (!ok || !mounted) return;
                  }
                  setState(() {
                    _items = [];
                    _ai = null;
                    _assumptions = [];
                    _stage = _Stage.input;
                  });
                },
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: GlossyButton(label: 'Save meal', busyLabel: 'Saving meal', busy: _saving, onPressed: _itemsValid ? _save : null),
          ),
        ],
      ),
    ];
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.onTap});
  final FoodItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bad = item.grams <= 0;
    return Semantics(
      button: true,
      label: '${item.name}, ${_n0(item.kcal)} kilocalories, ${_n0(item.proteinG)} grams protein. Tap to edit.',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(Q.radius),
          onTap: onTap,
          child: GlassCard(
            highlight: bad,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: text.titleSmall),
                      Text(
                        bad ? 'Enter grams above 0' : '${_g(item.grams)} g${item.edited ? ' · edited' : ''}',
                        style: text.bodySmall?.copyWith(color: bad ? Q.error : Q.textSecondary),
                      ),
                    ],
                  ),
                ),
                Text('${_n0(item.kcal)} kcal · ${_n0(item.proteinG)} g P', style: text.bodyMedium),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Edit one item. Grams rescale the nutrients until one of them is typed by hand (Q-009).
@visibleForTesting
class ItemSheet extends StatefulWidget {
  const ItemSheet({super.key, required this.item, required this.isNew});
  final FoodItem item;
  final bool isNew;

  @override
  State<ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<ItemSheet> {
  late FoodItem _it = widget.item;
  // Grams rescale from here, never from a half-typed value ("1" on the way to "150" would round small
  // values to 0). Moves forward only when a nutrient is typed by hand (Q-009).
  late FoodItem _base = widget.item;
  bool _touched = false; // a new item shows no error before the first keystroke
  late final _name = TextEditingController(text: _it.name);
  late final _grams = TextEditingController(text: _g(_it.grams));
  late final _kcal = TextEditingController(text: _g(_it.kcal));
  late final _p = TextEditingController(text: _g(_it.proteinG));
  late final _c = TextEditingController(text: _g(_it.carbsG));
  late final _f = TextEditingController(text: _g(_it.fatG));

  double? _num(String s) => double.tryParse(s.trim().replaceAll(',', '.'));
  bool get _gramsOk => (_num(_grams.text) ?? 0) > 0;
  // The table's limits (meal_items checks), so a typo can't make a meal that never saves.
  static String? _max(TextEditingController c, double max) =>
      (double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0) > max ? 'Max ${max.round()}' : null;
  String? get _gramsError =>
      !_gramsOk ? 'Enter grams above 0' : _max(_grams, 5000) ?? (_it.fiberG > 200 ? 'Fibre would pass 200 g' : null);
  bool get _ok =>
      _gramsError == null &&
      _name.text.trim().isNotEmpty &&
      [_max(_kcal, 5000), _max(_p, 500), _max(_c, 1000), _max(_f, 500)].every((e) => e == null);

  @override
  void dispose() {
    for (final c in [_name, _grams, _kcal, _p, _c, _f]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onGrams(String s) {
    final g = _num(s);
    setState(() {
      _it = g == null || g <= 0 ? _base : _base.withGrams(g); // empty or 0: the old numbers come back
      _kcal.text = _g(_it.kcal);
      _p.text = _g(_it.proteinG);
      _c.text = _g(_it.carbsG);
      _f.text = _g(_it.fatG);
    });
  }

  void _onNutrient() => setState(() {
    _it = _it.copyWith(
      kcal: _num(_kcal.text) ?? 0,
      proteinG: _num(_p.text) ?? 0,
      carbsG: _num(_c.text) ?? 0,
      fatG: _num(_f.text) ?? 0,
      edited: true,
    );
    _base = _it;
  });

  Widget _field(TextEditingController c, String label, {VoidCallback? onChanged, String? error}) => Expanded(
    child: TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.done,
      onChanged: (_) => onChanged?.call(),
      decoration: InputDecoration(labelText: label, errorText: error),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.isNew ? 'Add an item' : 'Edit item', style: text.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              maxLength: 80,
              onChanged: (_) => setState(() => _touched = true),
              autofocus: widget.isNew,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Name',
                errorText: (_touched || !widget.isNew) && _name.text.trim().isEmpty ? 'Enter a name' : null,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _field(_grams, 'Grams', onChanged: () => _onGrams(_grams.text), error: _gramsError),
                const SizedBox(width: 12),
                _field(_kcal, 'kcal', onChanged: _onNutrient, error: _max(_kcal, 5000)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _field(_p, 'Protein g', onChanged: _onNutrient, error: _max(_p, 500)),
                const SizedBox(width: 8),
                _field(_c, 'Carbs g', onChanged: _onNutrient, error: _max(_c, 1000)),
                const SizedBox(width: 8),
                _field(_f, 'Fat g', onChanged: _onNutrient, error: _max(_f, 500)),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                if (!widget.isNew) ...[
                  Expanded(
                    child: GlassButton(label: 'Delete', danger: true, onPressed: () => Navigator.pop(context, 'delete')),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: GlossyButton(
                    label: 'Done',
                    onPressed: _ok ? () => Navigator.pop(context, _it.copyWith(name: _name.text.trim(), grams: _num(_grams.text))) : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
