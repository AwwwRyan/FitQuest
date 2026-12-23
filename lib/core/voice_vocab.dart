/// Fixes what speech-to-text heard using the words the app expects (D-076).
///
/// 1. [best]: of the recogniser's guesses, take the one naming the most known phrases, but only
///    if its numbers match the top guess (never change reps, kg or grams).
/// 2. [fix] (only when [fuzzy]): replace a run of 1–3 words that *sounds the same* as a known
///    phrase ("car prices" → "calf raise"). Off for food: too many real words sound alike.
class VoiceVocab {
  VoiceVocab(Iterable<String> phrases, {required this.fuzzy, this.filler = const {}}) {
    add(phrases);
  }

  final bool fuzzy;

  /// Words that are never part of a name ("sets", "kg", "of"…); runs with them are left alone.
  final Set<String> filler;
  final _phrases = <String, List<String>>{}; // phrase -> stemmed words

  void add(Iterable<String> phrases) {
    for (final p in phrases) {
      final n = _norm(p);
      if (n.isNotEmpty) _phrases[n] = [for (final w in n.split(' ')) _stem(w)];
    }
  }

  /// The guess to use. [guesses] is in the recogniser's order, best first.
  String best(List<String> guesses) {
    if (guesses.isEmpty) return '';
    final top = guesses.first, nums = _numbers(top);
    var pick = top, score = _hits(top);
    for (final g in guesses.skip(1)) {
      final s = _hits(g);
      if (s > score && _numbers(g) == nums) (pick, score) = (g, s);
    }
    return pick;
  }

  String fix(String text) {
    if (!fuzzy) return text;
    final words = text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final stems = [for (final w in words) _stem(_norm(w))];
    final keep = List.filled(words.length, false);
    // Words already forming a known phrase are never touched.
    for (final p in _phrases.values) {
      for (var i = 0; i + p.length <= stems.length; i++) {
        if (_same(stems.sublist(i, i + p.length), p)) keep.fillRange(i, i + p.length, true);
      }
    }
    final out = <String>[];
    for (var i = 0; i < words.length;) {
      String? hit;
      var used = 1;
      for (var n = 3; n >= 1 && hit == null; n--) {
        if (i + n > words.length) continue;
        final run = stems.sublist(i, i + n);
        if (keep.sublist(i, i + n).any((k) => k) || run.any((w) => w.isEmpty || filler.contains(w) || filler.contains('${w}s') || RegExp(r'\d').hasMatch(w))) continue;
        hit = _closest(run);
        used = n;
      }
      if (hit == null) {
        out.add(words[i++]);
        continue;
      }
      final plural = words[i + used - 1].toLowerCase().endsWith('s') && !hit.endsWith('s');
      out.add(plural ? '${hit}s' : hit);
      i += used;
    }
    return out.join(' ');
  }

  String apply(List<String> guesses) => fix(best(guesses));

  /// The known phrase with as many words that sounds the same and is spelled at least half
  /// alike, or the same letters split differently ("dead lift" → "deadlift").
  String? _closest(List<String> run) {
    final letters = run.join(), key = _sound(letters);
    if (key.length < 3) return null; // too short to tell apart safely
    String? pick;
    var bestSim = 0.5;
    for (final MapEntry(key: phrase, value: stems) in _phrases.entries) {
      final target = stems.join();
      if (target == letters) return phrase;
      if (stems.length != run.length || _sound(target) != key) continue;
      final sim = 1 - _edit(letters, target) / (letters.length > target.length ? letters.length : target.length);
      if (sim >= bestSim) (pick, bestSim) = (phrase, sim);
    }
    return pick;
  }

  int _hits(String guess) {
    final s = ' ${[for (final w in _norm(guess).split(' ')) _stem(w)].join(' ')} ';
    return _phrases.values.where((p) => s.contains(' ${p.join(' ')} ')).length;
  }

  static bool _same(List<String> a, List<String> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static const _numberWords = {
    'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve',
    'fifteen', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'hundred', 'half', 'quarter',
  };

  static String _numbers(String s) =>
      [for (final w in _norm(s).split(' ')) if (RegExp(r'\d').hasMatch(w) || _numberWords.contains(w)) w].join(' ');

  static String _norm(String s) => s.toLowerCase().replaceAll('-', ' ').replaceAll(RegExp(r"[^a-z0-9. ]"), '').replaceAll(RegExp(r'\s+'), ' ').trim();

  /// "raises" and "raise" count as the same word.
  static String _stem(String w) => w.length > 3 && w.endsWith('s') && !w.endsWith('ss') ? w.substring(0, w.length - 1) : w;

  /// Sound key: consonant classes, vowels and l/r/h/w/y dropped, repeats collapsed.
  /// "car prices", "calf raises" and "cuff raises" all give the same key.
  static String _sound(String letters) {
    const classes = {'b': '1', 'f': '1', 'p': '1', 'v': '1', 'c': '2', 'g': '2', 'j': '2', 'k': '2', 'q': '2', 's': '2',
        'x': '2', 'z': '2', 'd': '3', 't': '3', 'm': '5', 'n': '5'};
    final b = StringBuffer();
    var last = '';
    for (final ch in letters.split('')) {
      final c = classes[ch] ?? '';
      if (c.isNotEmpty && c != last) b.write(c);
      if (c.isNotEmpty) last = c;
    }
    return b.toString();
  }

  static int _edit(String a, String b) {
    var prev = List.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = [i, ...List.filled(b.length, 0)];
      for (var j = 1; j <= b.length; j++) {
        final sub = prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
        final del = prev[j] + 1, ins = cur[j - 1] + 1;
        cur[j] = sub < del ? (sub < ins ? sub : ins) : (del < ins ? del : ins);
      }
      prev = cur;
    }
    return prev[b.length];
  }
}

/// Words in a workout description that are never part of an exercise name.
const workoutFiller = {
  'set', 'sets', 'rep', 'reps', 'x', 'kg', 'kilo', 'kilos', 'kilogram', 'pound', 'lb', 'lbs', 'km', 'mile',
  'minute', 'min', 'mins', 'second', 'sec', 'hour', 'at', 'of', 'for', 'and', 'then', 'with', 'did', 'i',
  'a', 'the', 'on', 'in', 'to', 'my', 'plus', 'time', 'times', 'each', 'round', 'rounds', 'today', 'body', 'weight',
  'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve',
  'fifteen', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'hundred', 'half',
};

/// Common foods, so the best guess favours food words (no sound-alike fixing for food).
const commonFoods = [
  'rice', 'brown rice', 'roti', 'chapati', 'paratha', 'naan', 'dal', 'dal makhani', 'rajma', 'chole', 'paneer',
  'paneer tikka', 'palak paneer', 'butter chicken', 'chicken curry', 'biryani', 'pulao', 'khichdi', 'idli', 'dosa',
  'masala dosa', 'sambar', 'upma', 'poha', 'curd', 'raita', 'lassi', 'chaas', 'samosa', 'pakora', 'dhokla',
  'bread', 'toast', 'butter', 'peanut butter', 'jam', 'egg', 'eggs', 'boiled egg', 'omelette', 'scrambled eggs',
  'oats', 'oatmeal', 'muesli', 'cornflakes', 'granola', 'milk', 'yogurt', 'greek yogurt', 'cheese', 'whey protein',
  'protein shake', 'banana', 'apple', 'orange', 'mango', 'grapes', 'papaya', 'watermelon', 'berries', 'dates',
  'almonds', 'cashews', 'walnuts', 'peanuts', 'chicken breast', 'grilled chicken', 'chicken', 'fish', 'salmon',
  'tuna', 'prawns', 'mutton', 'beef', 'pork', 'tofu', 'soya chunks', 'sprouts', 'salad', 'potato', 'sweet potato',
  'pasta', 'noodles', 'pizza', 'burger', 'sandwich', 'wrap', 'fries', 'soup', 'coffee', 'tea', 'chai', 'juice',
  'coke', 'beer', 'chocolate', 'ice cream', 'biscuits', 'cake', 'sugar', 'honey', 'ghee', 'olive oil', 'avocado',
  'broccoli', 'spinach', 'cucumber', 'tomato', 'onion', 'carrot', 'corn', 'peas', 'beans', 'hummus', 'quinoa',
];
