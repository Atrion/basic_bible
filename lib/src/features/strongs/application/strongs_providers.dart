import 'package:basic_bible/src/features/library/data/app_bible_repository.dart';
import 'package:basic_bible/src/features/reader/application/view_models/bible_library_view_models.dart';
import 'package:basic_bible/src/features/reader/application/view_models/reader_session_view_models.dart';
import 'package:basic_bible/src/features/strongs/data/strongs_lexicon.dart';
import 'package:basic_bible/src/features/strongs/models/strongs_models.dart';
import 'package:basic_bible/src/features/versification/application/versification_providers.dart';
import 'package:basic_bible/src/models/bible_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Most verses one Strong's number lists. Hebrew `H430` (God) is in about
/// 2,200 verses; a cap keeps the list responsive.
const int kStrongsConcordanceLimit = 1000;

/// A testament's dictionary (`true` for Hebrew), loaded once on first use.
final strongsLexiconProvider = FutureProvider.family<StrongsLexicon, bool>(
  (ref, hebrew) => StrongsLexicon.loadBundled(hebrew: hebrew),
);

/// The dictionary entry for a number, or null when it has none.
final strongsEntryProvider = FutureProvider.family<StrongsEntry?, StrongsId>((
  ref,
  id,
) async {
  final lexicon = await ref.watch(strongsLexiconProvider(id.isHebrew).future);
  return lexicon.lookup(id);
});

/// One book's original-language words (null for a book with none).
final strongsBookWordsProvider =
    FutureProvider.family<StrongsBookWords?, String>(
      (ref, bookId) => StrongsBookWords.loadBundled(bookId),
    );

/// [verse], read in the current translation, as the Strong's data numbers it
/// (English/KJV). A Hebrew, Latin or Greek Bible numbers some verses
/// differently (Psalm titles, Joel 2:28 and many more), so the verse is mapped
/// first; for an English Bible it comes back unchanged.
final strongsEnglishVerseProvider =
    FutureProvider.family<BibleReference, BibleReference>((ref, verse) async {
      final translationId = ref.watch(currentTranslationProvider);
      final table = await ref.watch(versificationTableProvider.future);
      return table.toEnglishReference(verse, translationId);
    }, dependencies: [currentTranslationProvider]);

/// How the words tagged with [StrongsId] are parsed in a verse: every
/// occurrence, in reading order.
final strongsParsingProvider =
    FutureProvider.family<
      List<StrongsVerseWord>,
      ({BibleReference verse, StrongsId id})
    >((ref, query) async {
      if (query.verse.verse == null) return const [];
      final verse = await ref.watch(
        strongsEnglishVerseProvider(query.verse).future,
      );
      final number = verse.verse;
      if (number == null) return const [];
      final book = await ref.watch(
        strongsBookWordsProvider(verse.bookId).future,
      );
      if (book == null) return const [];
      return [
        for (final word in book.wordsOf(verse.chapter, number))
          if (word.id == query.id) word,
      ];
    }, dependencies: [strongsEnglishVerseProvider]);

/// The people and places data, loaded once on first use.
final strongsNamesDataProvider = FutureProvider<StrongsNames>(
  (ref) => StrongsNames.loadBundled(),
);

/// The person or place records for a number (empty for an ordinary word).
final strongsNamesForProvider =
    FutureProvider.family<List<StrongsName>, StrongsId>((ref, id) async {
      final names = await ref.watch(strongsNamesDataProvider.future);
      return names.lookup(id);
    });

/// Verses of the current translation tagged with a Strong's number. Empty for
/// a translation that carries no Strong's data.
final strongsConcordanceProvider = FutureProvider.autoDispose
    .family<List<StrongsVerseHit>, StrongsId>((ref, id) async {
      final translationId = ref.watch(currentTranslationProvider);
      final repository = ref.watch(bibleRepositoryProvider);
      return repository.searchStrongs(
        translationId,
        id,
        limit: kStrongsConcordanceLimit,
      );
    }, dependencies: [currentTranslationProvider]);
