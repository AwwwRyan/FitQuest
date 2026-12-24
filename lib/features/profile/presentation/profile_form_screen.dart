import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/glass_kit.dart';
import '../../../core/photo.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/time.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/data/auth_repository.dart';
import '../data/profile_repository.dart';
import '../domain/profile.dart';
import '../domain/targets.dart';

const _activityText = {
  ActivityLevel.sedentary: ('Sedentary', 'Desk job, little exercise'),
  ActivityLevel.light: ('Light', 'Training 1–3 days a week'),
  ActivityLevel.moderate: ('Moderate', 'Training 3–5 days a week'),
  ActivityLevel.active: ('Active', 'Hard training 6–7 days a week'),
  ActivityLevel.veryActive: ('Very active', 'Physical job plus daily training'),
};

/// First-run setup and later profile editing (same form, D-038 scope).
class ProfileFormScreen extends ConsumerStatefulWidget {
  const ProfileFormScreen({super.key, this.editing = false});
  final bool editing;

  @override
  ConsumerState<ProfileFormScreen> createState() => _ProfileFormScreenState();
}

class _ProfileFormScreenState extends ConsumerState<ProfileFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  Sex _sex = Sex.male;
  DateTime? _dob;
  ActivityLevel _activity = ActivityLevel.moderate;
  Goal _goal = Goal.maintain;
  String _timezone = 'UTC';
  bool _saving = false;
  String? _error;
  double? _originalWeight;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authSessionProvider).value?.user;
    _name.text =
        (user?.userMetadata?['full_name'] as String?)?.split(' ').first ?? '';
    final p = ref.read(profileProvider).value;
    if (p != null) {
      _name.text = p.displayName;
      _sex = p.sex;
      _dob = p.dateOfBirth;
      _height.text = _fmt(p.heightCm);
      _activity = p.activityLevel;
      _goal = p.goal;
      _timezone = p.timezone;
      _originalWeight = ref.read(latestWeightProvider).value;
      if (_originalWeight != null) _weight.text = _fmt(_originalWeight!);
    }
    // Always re-read the device zone: saving heals a profile stored as UTC by the old fallback.
    deviceTimezone().then((z) {
      if (mounted) setState(() => _timezone = z);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  double? get _heightV => double.tryParse(_height.text.trim());
  double? get _weightV => double.tryParse(_weight.text.trim());

  /// Live preview; null until every input is valid.
  Targets? get _preview {
    final h = _heightV, w = _weightV, d = _dob;
    if (h == null || w == null || d == null) return null;
    try {
      return calculateTargets(
        sex: _sex,
        dateOfBirth: d,
        today: todayIn(_timezone),
        heightCm: h,
        weightKg: w,
        activity: _activity,
        goal: _goal,
      );
    } on InvalidTargetInput {
      return null;
    }
  }

  String? _numberRule(String? v, double min, double max, String unit) {
    final n = double.tryParse((v ?? '').trim());
    if (n == null) return 'Enter a number';
    if (n < min || n > max) return 'Between ${_fmt(min)} and ${_fmt(max)} $unit';
    return null;
  }

  Future<void> _pickDob() async {
    final today = todayIn(_timezone);
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(today.year - 25, today.month, today.day),
      firstDate: DateTime(today.year - maxAge, today.month, today.day),
      lastDate: DateTime(today.year - minAge, today.month, today.day),
      helpText: 'Date of birth (age $minAge or over)',
    );
    if (picked != null) setState(() => _dob = DateTime(picked.year, picked.month, picked.day));
  }

  Future<void> _save() async {
    final dobMissing = _dob == null;
    final valid = _form.currentState!.validate();
    if (!valid || dobMissing) {
      setState(() => _error = dobMissing ? 'Pick your date of birth.' : null);
      return;
    }
    final uid = ref.read(authSessionProvider).value?.user.id;
    if (uid == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(profileRepositoryProvider);
      await repo.saveProfile(
        Profile(
          id: uid,
          displayName: _name.text.trim(),
          sex: _sex,
          dateOfBirth: _dob!,
          heightCm: _heightV!,
          activityLevel: _activity,
          goal: _goal,
          timezone: _timezone,
        ),
      );
      if (_originalWeight == null || _weightV != _originalWeight) {
        await repo.addWeight(
          uid,
          _weightV!,
        ); // a new entry, never an overwrite (D-027)
      }
      ref.invalidate(profileProvider);
      ref.invalidate(latestWeightProvider);
      await ref.read(profileProvider.future);
      if (!mounted) return;
      if (widget.editing) {
        context.pop();
      } else {
        context.go('/home');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              "Couldn't save your profile. Check your connection and try again.",
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  Widget _label(TextTheme text, String t) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(t, style: text.titleSmall),
  );

  static const _unit = TextStyle(color: Q.textSecondary, fontSize: 14);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final t = _preview;
    final dobText = _dob == null ? 'DD / MM / YYYY' : DateFormat('dd / MM / yyyy').format(_dob!);
    return Scaffold(
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 20, 20, 40),
          children: [
            ...staggered([
            Row(
              children: [
                if (widget.editing) ...[
                  Semantics(
                    button: true,
                    label: 'Back to profile',
                    excludeSemantics: true,
                    child: PressScale(
                      child: GestureDetector(
                        onTap: () => context.pop(),
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: GlassSurface(child: Center(child: Icon(Icons.chevron_left, color: Q.text))),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(widget.editing ? 'Edit profile' : 'Set up your profile', style: text.headlineMedium),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.editing ? 'Changes update your daily targets.' : 'A minute now, and your targets are ready.',
                        style: text.bodySmall?.copyWith(color: Q.textSecondary, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _PhotoPicker(name: _name.text, enabled: widget.editing),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label(text, 'Name'),
                      FocusPulse(
                        child: TextFormField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          maxLength: 60,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(hintText: 'What should we call you?', counterText: ''),
                          validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a name' : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _label(text, 'Sex'),
            GlassSegmentedControl<Sex>(
              semanticLabel: 'Sex',
              options: const [GlassOption(Sex.male, 'Male'), GlassOption(Sex.female, 'Female')],
              selected: _sex,
              onChanged: (v) => setState(() => _sex = v),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text('Used only to estimate your calorie needs.', style: text.bodySmall?.copyWith(color: Q.textSecondary)),
            ),
            const SizedBox(height: 22),
            _label(text, 'Date of birth'),
            Semantics(
              button: true,
              label: 'Date of birth, ${_dob == null ? 'not set' : DateFormat.yMMMd().format(_dob!)}',
              excludeSemantics: true,
              child: PressScale(
                child: InkWell(
                  borderRadius: BorderRadius.circular(Q.radiusField),
                  onTap: _pickDob,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      suffixIcon: Icon(Icons.calendar_month_outlined, color: Q.textSecondary),
                    ),
                    child: Text(
                      dobText,
                      style: text.bodyLarge?.copyWith(color: _dob == null ? Q.placeholder : Q.text),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label(text, 'Height'),
                      FocusPulse(
                        child: TextFormField(
                          controller: _height,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(hintText: '175', suffixText: 'cm', suffixStyle: _unit),
                          onChanged: (_) => setState(() {}),
                          validator: (v) => _numberRule(v, minHeightCm, maxHeightCm, 'cm'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label(text, 'Weight'),
                      FocusPulse(
                        child: TextFormField(
                          controller: _weight,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(hintText: '72.4', suffixText: 'kg', suffixStyle: _unit),
                          onChanged: (_) => setState(() {}),
                          validator: (v) => _numberRule(v, minWeightKg, maxWeightKg, 'kg'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _label(text, 'How active are you on a normal week?'),
            Semantics(
              container: true,
              label: 'Activity level',
              child: Column(
                children: [
                  for (final a in ActivityLevel.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GlassRadioTile(
                        title: _activityText[a]!.$1,
                        description: _activityText[a]!.$2,
                        selected: _activity == a,
                        onTap: () => setState(() => _activity = a),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _label(text, 'Your goal'),
            GlassSegmentedControl<Goal>(
              semanticLabel: 'Goal',
              options: const [
                GlassOption(Goal.lose, 'Lose'),
                GlassOption(Goal.maintain, 'Maintain'),
                GlassOption(Goal.gain, 'Gain'),
              ],
              selected: _goal,
              onChanged: (v) => setState(() => _goal = v),
            ),
            const SizedBox(height: 22),
            _TargetPreview(targets: t),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(_error!, style: text.bodyMedium?.copyWith(color: Q.error)),
              ),
            ],
          ]),
          // Not staggered: the list builds it only when scrolled near, so its entrance played late and half-masked.
          const SizedBox(height: 22),
          GlossyButton(
            label: widget.editing ? 'Save changes' : 'Create profile',
            busyLabel: widget.editing ? 'Saving changes' : 'Creating profile',
            busy: _saving,
            onPressed: _save,
          ),
        ],
        ),
      ),
    );
  }
}

class _TargetPreview extends StatelessWidget {
  const _TargetPreview({required this.targets});
  final Targets? targets;

  Widget _tile(TextTheme text, String label, Widget value) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Q.bg.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.bodySmall?.copyWith(color: const Color(0xFFD7CFF5))),
          const SizedBox(height: 4),
          value,
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final t = targets;
    final big = text.titleLarge?.copyWith(fontSize: 20);
    return GradientCard(
      padding: const EdgeInsets.all(18),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: motionCurve,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('Your daily targets', style: text.titleMedium?.copyWith(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700)),
                Text('Updates as you edit', style: text.bodySmall?.copyWith(color: const Color(0xFFEDE0FF))),
              ],
            ),
            const SizedBox(height: 14),
            if (t == null)
              Text('Fill in the details above to see them.', style: text.bodyMedium?.copyWith(color: Q.textTertiary))
            else
              Semantics(
                label: 'Calories ${t.kcal}, protein ${t.proteinG} grams, water ${litres(t.waterMl)}',
                excludeSemantics: true,
                child: Row(
                  children: [
                    _tile(text, 'Calories', CountUp(t.kcal, style: big)),
                    const SizedBox(width: 8),
                    _tile(text, 'Protein', CountUp(t.proteinG, suffix: ' g', style: big)),
                    const SizedBox(width: 8),
                    _tile(text, 'Water', Text(litres(t.waterMl), style: big)),
                  ],
                ),
              ),
            if (t != null && t.floorApplied)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'We don\'t set targets below ${t.kcal} kcal, so yours is set to that.',
                  style: text.bodySmall?.copyWith(color: const Color(0xFFEDE0FF)),
                ),
              ),
            if (t != null && t.adjustmentOverridden)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'Your goal is set to maintain for now. We don\'t offer a calorie deficit at your current height and weight.',
                  style: text.bodySmall?.copyWith(color: const Color(0xFFEDE0FF)),
                ),
              ),
            const SizedBox(height: 14),
            Text(
              'Estimated from your height, weight, age and activity. These are starting points, not medical advice.',
              style: text.bodySmall?.copyWith(color: const Color(0xFFEDE0FF), height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

/// The avatar in the edit form: tap to take or pick a photo, which uploads at once (not on
/// Save); "Remove photo" when one exists. Off on the first-run form until the profile exists (D-086).
class _PhotoPicker extends ConsumerStatefulWidget {
  const _PhotoPicker({required this.name, required this.enabled});
  final String name;
  final bool enabled;

  @override
  ConsumerState<_PhotoPicker> createState() => _PhotoPickerState();
}

class _PhotoPickerState extends ConsumerState<_PhotoPicker> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(String uid) work, String ok) async {
    final uid = ref.read(authSessionProvider).value?.user.id;
    if (uid == null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await work(uid);
      ref.invalidate(profileProvider);
      showGlassToast(messenger, ok);
    } catch (_) {
      showGlassToast(messenger, "Couldn't update your photo. Try again.", icon: Icons.error_outline);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick() async {
    final camera = await showGlassChoice(
      context,
      title: 'Profile photo',
      message: 'Take a new photo or choose one from your gallery.',
      confirmLabel: 'Camera',
      cancelLabel: 'Gallery',
      icon: Icons.photo_camera_outlined,
    );
    if (camera == null || !mounted) return;
    final jpeg = await pickAndCompress(camera: camera, size: 512);
    if (jpeg == null || !mounted) return;
    await _run((uid) => ref.read(profileRepositoryProvider).uploadAvatar(uid, jpeg), 'Photo updated');
  }

  @override
  Widget build(BuildContext context) {
    final bytes = ref.watch(avatarImageProvider).value;
    final has = ref.watch(profileProvider).value?.avatarUpdatedAt != null;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Stack(alignment: Alignment.center, children: [
        Avatar(
          name: widget.name,
          size: 88,
          image: bytes == null ? null : MemoryImage(bytes),
          onTap: widget.enabled && !_busy ? _pick : null,
          semanticLabel: has ? 'Change profile photo' : 'Add a profile photo',
        ),
        if (_busy) const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5, color: Q.lavender)),
      ]),
      if (widget.enabled && has && !_busy)
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Q.textSecondary, minimumSize: const Size(48, 48)),
          onPressed: () async {
            final ok = await showGlassConfirm(
              context,
              title: 'Remove your photo?',
              message: 'It is deleted from QuestFit. Your initial shows instead.',
              confirmLabel: 'Remove photo',
              cancelLabel: 'Keep photo',
              icon: Icons.delete_outline,
              danger: true,
            );
            if (ok && mounted) await _run((uid) => ref.read(profileRepositoryProvider).removeAvatar(uid), 'Photo removed');
          },
          child: const Text('Remove photo'),
        ),
    ]);
  }
}
