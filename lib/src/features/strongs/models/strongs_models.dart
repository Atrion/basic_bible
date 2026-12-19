import 'package:basic_bible/src/models/bible_models.dart';
import 'package:equatable/equatable.dart';

/// A Strong's number such as `H430` or `G25`: the testament letter and the
/// number without padding. Bible data pads the number differently (`H0430`,
/// `H430`) and OSIS marks it `strong:H430`; [StrongsId.tryParse] reads all of
/// them, so a number from any translation finds the same dictionary entry.
class StrongsId extends Equatable {
  const StrongsId(this.isHebrew, this.number);

  final bool isHebrew;
  final int number;

  /// `H430` / `G25`: the key used by the lexicon.
  String get key => '${isHebrew ? 'H' : 'G'}$number';

  /// The number as zero-padded to four digits (`H0430`), which is how the
  /// bundled KJV and ASV store it.
  String get padded =>
      '${isHebrew ? 'H' : 'G'}${number.toString().padLeft(4, '0')}';

  static final RegExp _pattern = RegExp(
    r"^(?:strong'?s?[:\s-]*)?([hg])\s*0*(\d{1,5})[a-z]?$",
    caseSensitive: false,
  );

  /// Reads `H430`, `h0430`, `strong:H430`, `Strong's G25` and the like.
  /// Returns null for anything else (including 0 and numbers past 99999).
  /// Strong's own numbers are Hebrew 1-8674 and Greek 1-5624; the dictionary
  /// also holds STEP's extra ones above those (Hebrew prefixes and suffixes
  /// H9001-H9049, Greek words Strong's lacks G6000 and up, five digits for a few).
  static StrongsId? tryParse(String? text) {
    if (text == null) return null;
    final match = _pattern.firstMatch(text.trim());
    if (match == null) return null;
    final isHebrew = match.group(1)!.toLowerCase() == 'h';
    final number = int.parse(match.group(2)!);
    if (number < 1 || number > 99999) return null;
    return StrongsId(isHebrew, number);
  }

  /// Every Strong's number tagged on [span] (the parsers store it under
  /// `strongs`, USFM under `strong`; a word may carry several, separated by
  /// spaces, commas or `|`).
  static List<StrongsId> fromSpan(BibleVerseSpan span) {
    final raw = span.metadata['strongs'] ?? span.metadata['strong'];
    if (raw == null) return const [];
    return [
      for (final part in raw.split(RegExp(r'[\s,;|]+')))
        if (tryParse(part) case final id?) id,
    ];
  }

  @override
  List<Object?> get props => [isHebrew, number];

  @override
  String toString() => key;
}

/// One dictionary entry from Strong's Concise Dictionary.
class StrongsEntry extends Equatable {
  const StrongsEntry({
    required this.id,
    required this.word,
    required this.transliteration,
    required this.pronunciation,
    this.gloss,
    this.partOfSpeech,
    this.origin,
    this.definition,
    this.kjvUsage,
    this.fullDefinition,
    this.senses = const [],
    this.meaningSource = StrongsMeaningSource.stepBible,
  });

  final StrongsId id;

  /// The original-language word (Hebrew or Greek script).
  final String word;
  final String transliteration;
  final String pronunciation;

  /// A short modern gloss ("God", "to love"), from STEP Bible.
  final String? gloss;

  /// What kind of word it is, in words ("Hebrew Noun (Masculine)").
  final String? partOfSpeech;

  /// Derivation, e.g. `plural of {H433};`. `{H433}` marks another entry.
  final String? origin;

  /// Strong's definition, e.g. `to love (in a social or moral sense)`.
  final String? definition;

  /// How the King James Version renders the word.
  final String? kjvUsage;

  /// The fuller Greek definition from Abbott-Smith's Manual Greek Lexicon
  /// (public domain). Greek only.
  final String? fullDefinition;

  /// The word's meanings in the reader's language, when the app's language
  /// has a dictionary of its own (see [localizeStrongsEntry]); empty for
  /// English and until that language's file has been downloaded.
  final List<StrongsSense> senses;

  /// Where [gloss] and [senses] come from.
  final StrongsMeaningSource meaningSource;

  factory StrongsEntry.fromJson(StrongsId id, Map<String, dynamic> json) {
    String? text(String key) {
      final value = json[key];
      return value is String && value.isNotEmpty ? value : null;
    }

    return StrongsEntry(
      id: id,
      word: text('w') ?? '',
      transliteration: text('t') ?? '',
      pronunciation: text('p') ?? '',
      gloss: text('g'),
      partOfSpeech: text('m'),
      origin: text('d'),
      definition: text('x'),
      kjvUsage: text('k'),
      fullDefinition: text('a'),
    );
  }

  @override
  List<Object?> get props => [
    id,
    word,
    transliteration,
    pronunciation,
    gloss,
    partOfSpeech,
    origin,
    definition,
    kjvUsage,
    fullDefinition,
    senses,
    meaningSource,
  ];

  /// This entry with [gloss] and [senses] in the reader's language.
  StrongsEntry withMeanings({
    required String? gloss,
    required List<StrongsSense> senses,
    required StrongsMeaningSource source,
  }) => StrongsEntry(
    id: id,
    word: word,
    transliteration: transliteration,
    pronunciation: pronunciation,
    gloss: gloss,
    partOfSpeech: partOfSpeech,
    origin: origin,
    definition: definition,
    kjvUsage: kjvUsage,
    fullDefinition: fullDefinition,
    senses: senses,
    meaningSource: source,
  );
}

/// Where an entry's short meanings come from.
enum StrongsMeaningSource {
  /// STEPBible's English glosses, the bundled default.
  stepBible,

  /// The United Bible Societies' open dictionary in the reader's language.
  ubs,

  /// STEPBible's glosses, machine-translated into the reader's language.
  translatedGlosses,
}

/// One meaning of a word in the reader's language: a gloss (several
/// synonyms, comma separated) and, for UBS dictionaries, a short definition.
class StrongsSense extends Equatable {
  const StrongsSense({required this.gloss, this.meaning});

  final String gloss;
  final String? meaning;

  /// Reads the published form: `[gloss]` or `[gloss, meaning]`.
  static StrongsSense? fromJson(Object? json) {
    if (json is! List || json.isEmpty || json.first is! String) return null;
    final gloss = (json.first as String).trim();
    if (gloss.isEmpty) return null;
    final meaning = json.length > 1 && json[1] is String
        ? (json[1] as String).trim()
        : '';
    return StrongsSense(
      gloss: gloss,
      meaning: meaning.isEmpty ? null : meaning,
    );
  }

  @override
  List<Object?> get props => [gloss, meaning];
}

/// [entry] with its meanings in the reader's language, when there are any:
/// - [ubsSenses] (the UBS dictionary's meanings for the entry's number)
///   become the entry's meanings, and the first one's gloss its short gloss;
/// - otherwise [glossTranslations] (English gloss to translated gloss)
///   translate the entry's STEPBible gloss; a gloss without a translation
///   stays in English.
/// Without either, [entry] is returned unchanged.
StrongsEntry localizeStrongsEntry(
  StrongsEntry entry, {
  List<StrongsSense>? ubsSenses,
  Map<String, String>? glossTranslations,
}) {
  if (ubsSenses != null && ubsSenses.isNotEmpty) {
    return entry.withMeanings(
      gloss: ubsSenses.first.gloss,
      senses: ubsSenses,
      source: StrongsMeaningSource.ubs,
    );
  }
  final translated = entry.gloss == null
      ? null
      : glossTranslations?[entry.gloss];
  if (translated == null) return entry;
  return entry.withMeanings(
    gloss: translated,
    senses: const [],
    source: StrongsMeaningSource.translatedGlosses,
  );
}

/// A verse that uses a Strong's number, with the words that carry it.
class StrongsVerseHit extends Equatable {
  const StrongsVerseHit({required this.hit, required this.words});

  final BibleSearchHit hit;

  /// Distinct texts of the tagged words in this verse, for highlighting.
  final List<String> words;

  @override
  List<Object?> get props => [hit, words];
}

/// A word of a verse with the Strong's number(s) it carries.
class StrongsWord extends Equatable {
  const StrongsWord({required this.text, required this.ids});

  final String text;
  final List<StrongsId> ids;

  /// The tagged words of [verse], in reading order.
  static List<StrongsWord> fromVerse(BibleVerse verse) {
    final words = <StrongsWord>[];
    for (final span in verse.spans) {
      final ids = StrongsId.fromSpan(span);
      final text = span.text.trim();
      if (ids.isEmpty || text.isEmpty) continue;
      words.add(StrongsWord(text: text, ids: ids));
    }
    return words;
  }

  @override
  List<Object?> get props => [text, ids];
}

/// Distinct texts of the words of [spans] tagged with [id].
List<String> strongsWordsFor(Iterable<BibleVerseSpan> spans, StrongsId id) {
  final words = <String>[];
  for (final span in spans) {
    final text = span.text.trim();
    if (text.isEmpty || !StrongsId.fromSpan(span).contains(id)) continue;
    if (!words.contains(text)) words.add(text);
  }
  return words;
}

/// In-memory counterpart of the database concordance, for session-only
/// translations that have no database.
List<StrongsVerseHit> searchStrongsInMemory(
  List<BibleBook> books,
  StrongsId id, {
  int limit = 1000,
}) {
  final hits = <StrongsVerseHit>[];
  for (final book in books) {
    for (final chapter in book.chapters) {
      for (final verse in chapter.verses) {
        final words = strongsWordsFor(verse.spans, id);
        if (words.isEmpty) continue;
        hits.add(
          StrongsVerseHit(
            hit: BibleSearchHit(
              bookId: book.id,
              chapter: chapter.number,
              verse: verse.number,
              text: verse.text,
            ),
            words: words,
          ),
        );
        if (hits.length >= limit) return hits;
      }
    }
  }
  return hits;
}

/// One word of a verse in the original language, as tagged by STEP Bible:
/// the form as written, how it is pronounced, and how it is parsed here.
class StrongsVerseWord extends Equatable {
  const StrongsVerseWord({
    required this.id,
    required this.form,
    required this.transliteration,
    required this.parsing,
    this.gloss = '',
    this.editions = const [],
    this.variants = '',
  });

  final StrongsId id;
  final String form;
  final String transliteration;

  /// What the word means in this verse, as STEP Bible words it ("we have
  /// seen"), as opposed to the dictionary meaning of its number.
  final String gloss;

  /// The Greek editions that have this word (`NA28`, `TR`, `Byz` ...). Empty
  /// for a word every edition has. For Hebrew, `Q` marks a Qere reading: a
  /// scribal correction of the written text.
  final List<String> editions;

  /// How another reading has this word, as plain text: other Greek editions
  /// that read it differently ("ἐπετίμα (epetima) he was rebuking [TR+Byz]"),
  /// or for a Hebrew Qere the Ketiv, the form that is written. Empty when
  /// every source agrees.
  final String variants;

  /// Whether this Hebrew word is a Qere (scribal correction) reading.
  bool get isQere => editions.length == 1 && editions.first == 'Q';

  /// The parsing in words ("Verb · Qal · Perfect · Third · Masculine ·
  /// Singular").
  final String parsing;

  @override
  List<Object?> get props => [
    id,
    form,
    transliteration,
    parsing,
    gloss,
    editions,
    variants,
  ];
}

/// A person or place from STEP Bible's proper-names data.
class StrongsName extends Equatable {
  const StrongsName({
    required this.name,
    this.kind,
    this.description,
    this.brief,
    this.summary,
    this.parents,
    this.siblings,
    this.partners,
    this.children,
    this.tribe,
    this.verses = const [],
  });

  final String name;

  /// `Male`, `Female`, `Place` and the like.
  final String? kind;
  final String? description;
  final String? brief;
  final String? summary;
  final String? parents;
  final String? siblings;
  final String? partners;
  final String? children;
  final String? tribe;

  /// Verses (`MAT.10.4`) where this record is named. Only kept for a number that
  /// names several people, so the right one can be picked from the verse.
  final List<String> verses;

  factory StrongsName.fromJson(Map<String, dynamic> json) {
    String? text(String key) {
      final value = json[key];
      return value is String && value.trim().isNotEmpty ? value.trim() : null;
    }

    return StrongsName(
      name: text('n') ?? '',
      kind: text('k'),
      description: text('d'),
      brief: text('b'),
      summary: text('x'),
      parents: text('p'),
      siblings: text('s'),
      partners: text('w'),
      children: text('o'),
      tribe: text('t'),
      verses: [
        if (json['v'] is List)
          for (final v in json['v'] as List<dynamic>)
            if (v is String) v,
      ],
    );
  }

  @override
  List<Object?> get props => [
    name,
    kind,
    description,
    brief,
    summary,
    parents,
    siblings,
    partners,
    children,
    tribe,
    verses,
  ];
}

/// The records that fit an entry whose kind of word reads [morph] ("Proper
/// Name of a Male Person", "... of a Location"). One Strong's number can name
/// many people ("Judas" is seven men), so this narrows by sex and by person or
/// place, and drops repeats. When nothing fits, all of them are kept: STEP
/// links the number to them, even where its word type says something else.
///
/// [verse] (`MAT.10.4`) narrows further to the people named in that verse, when
/// any are listed there.
List<StrongsName> relevantStrongsNames(
  List<StrongsName> all,
  String? morph, {
  String? verse,
  int limit = 10,
}) {
  final m = (morph ?? '').toLowerCase();
  String? kind;
  if (m.contains('feminine') || m.contains('female')) {
    kind = 'Female';
  } else if (m.contains('masculine') || m.contains('male')) {
    kind = 'Male';
  } else if (m.contains('location') || m.contains('place')) {
    kind = 'Place';
  }
  var chosen = kind == null
      ? all
      : all.where((name) => name.kind == kind).toList();
  if (chosen.isEmpty) chosen = all;
  if (verse != null && chosen.length > 1) {
    final named = chosen.where((name) => name.verses.contains(verse)).toList();
    if (named.isNotEmpty) chosen = named;
  }
  final seen = <String>{};
  return [
    for (final name in chosen)
      if (seen.add('${name.name}|${name.brief ?? name.description}')) name,
  ].take(limit).toList();
}
