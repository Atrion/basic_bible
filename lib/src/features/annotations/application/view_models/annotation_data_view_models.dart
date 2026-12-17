import 'package:basic_bible/src/features/annotations/application/view_models/annotation_preferences_view_models.dart';
import 'package:basic_bible/src/features/annotations/data/user_annotation_repository.dart';
import 'package:basic_bible/src/features/annotations/models/tag_catalog.dart';
import 'package:basic_bible/src/features/annotations/models/user_annotations.dart';
import 'package:basic_bible/src/features/reader/application/view_models/bible_library_view_models.dart';
import 'package:basic_bible/src/features/reader/application/view_models/reader_session_view_models.dart';
import 'package:basic_bible/src/features/sync/application/view_models/sync_view_models.dart';
import 'package:basic_bible/src/features/sync/models/sync_choices.dart';
import 'package:basic_bible/src/features/versification/application/versification_providers.dart';
import 'package:basic_bible/src/models/bible_models.dart';
import 'package:basic_bible/src/services/app_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:basic_bible/src/services/trusted_clock.dart';

final userAnnotationRepositoryProvider = Provider<UserAnnotationRepository>((
  ref,
) {
  return UserAnnotationRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(localChangeSyncTriggerProvider(SyncDataType.notes)),
  );
});

final userAnnotationsProvider = StreamProvider<List<UserAnnotation>>((ref) {
  return ref.watch(userAnnotationRepositoryProvider).watchAnnotations();
});

/// Every tag used on the user's notes, for tag autocomplete and the Notes
/// screen's Tags filter. Rebuilt once per annotation change, not per
/// keystroke; empty while notes are still loading.
final tagCatalogProvider = Provider<TagCatalog>((ref) {
  final annotations = ref.watch(userAnnotationsProvider).value;
  if (annotations == null) return TagCatalog.empty;
  return TagCatalog.fromAnnotations(annotations);
});

/// The translation id annotation lookups should be restricted to, or `null`
/// when [showNotesAcrossTranslationsProvider] is enabled and matches should
/// ignore translation entirely (book/chapter/verse only).
final annotationTranslationFilterProvider = Provider<String?>((ref) {
  final showAcrossTranslations = ref.watch(showNotesAcrossTranslationsProvider);
  if (showAcrossTranslations) return null;
  return ref.watch(currentTranslationProvider);
}, dependencies: [currentTranslationProvider]);

/// How to move a note's verse into the numbering of the Bible being read, or
/// `null` when nothing needs moving: notes are limited to the current
/// translation (their own numbering), or the verse-numbering table has not
/// loaded yet (English numbering is assumed until it does).
final annotationNumberingProvider = Provider<AnnotationNumbering?>(
  (ref) {
    if (ref.watch(annotationTranslationFilterProvider) != null) return null;
    final table = ref.watch(versificationTableProvider).value;
    if (table == null) return null;
    final reader = ref.watch(currentTranslationProvider);
    return (link) => table.convert(
      BibleReference(
        bookId: link.bookId,
        chapter: link.chapter,
        verse: link.verse,
      ),
      fromTranslation: link.translationId,
      toTranslation: reader,
    );
  },
  dependencies: [
    annotationTranslationFilterProvider,
    currentTranslationProvider,
  ],
);

/// Annotations matching [annotationTranslationFilterProvider] indexed by
/// `"bookId:chapter"`.
///
/// Rebuilt once per annotation change. The reader renders hundreds of verses
/// per frame in continuous mode; looking each verse up in its chapter bucket
/// is O(annotations-in-chapter) instead of scanning the entire annotation
/// list per verse.
final annotationsByChapterProvider =
    Provider<Map<String, List<UserAnnotation>>>(
      (ref) {
        final annotations =
            ref.watch(userAnnotationsProvider).value ?? const [];
        final translationFilter = ref.watch(
          annotationTranslationFilterProvider,
        );
        final numbering = ref.watch(annotationNumberingProvider);
        final index = <String, List<UserAnnotation>>{};
        for (final annotation in annotations) {
          // A multi-verse annotation can span chapters; register it in each
          // chapter bucket exactly once.
          final seenChapters = <String>{};
          for (final link in annotation.allVerses) {
            if (translationFilter != null &&
                link.translationId != translationFilter) {
              continue;
            }
            // Across translations, a note sits in the chapter it has in the
            // numbering of the Bible being read.
            final at = numbering?.call(link);
            final key = annotationChapterKey(
              at?.bookId ?? link.bookId,
              at?.chapter ?? link.chapter,
            );
            if (seenChapters.add(key)) {
              index.putIfAbsent(key, () => []).add(annotation);
            }
          }
        }
        return index;
      },
      dependencies: [
        annotationTranslationFilterProvider,
        annotationNumberingProvider,
      ],
    );

/// Key format used by [annotationsByChapterProvider].
String annotationChapterKey(String bookId, int chapter) => '$bookId:$chapter';

/// Exposes only the annotations relevant to the chapter currently visible
/// in the reader so presentation code can stay chapter-focused.
final visibleChapterAnnotationsProvider = Provider<List<UserAnnotation>>((ref) {
  final currentReference = ref.watch(currentReferenceProvider);
  final byChapter = ref.watch(annotationsByChapterProvider);
  return byChapter[annotationChapterKey(
        currentReference.bookId,
        currentReference.chapter,
      )] ??
      const [];
}, dependencies: [currentReferenceProvider, annotationsByChapterProvider]);

AnnotationVerseLink buildAnnotationVerseLink({
  required BibleReference reference,
  required BibleTranslation translation,
}) {
  return AnnotationVerseLink(
    bookId: reference.bookId,
    chapter: reference.chapter,
    verse: reference.verse ?? 1,
    translationId: translation.id,
    translationName: translation.name,
  );
}

UserAnnotation draftToAnnotation(AnnotationEditorDraft draft) {
  final now = TrustedClock.instance.now();
  return UserAnnotation(
    id: draft.editingAnnotationId,
    type: draft.type,
    primaryVerse: draft.primaryVerse,
    noteText: draft.noteText.trim().isEmpty ? null : draft.noteText.trim(),
    highlightColorValue: draft.highlightColorValue,
    labels: draft.labels,
    linkedVerses: draft.linkedVerses,
    createdAt: draft.createdAt ?? now,
    updatedAt: now,
  );
}

/// Returns the [BibleTranslation] currently selected by the user, or `null`
/// if the translation list hasn't loaded or the id is no longer present.
/// Callers must guard against null before saving annotation metadata.
Future<BibleTranslation?> resolveCurrentTranslation(WidgetRef ref) async {
  final currentTranslationId = ref.read(currentTranslationProvider);
  final available = await ref.read(availableTranslationsProvider.future);
  for (final t in available) {
    if (t.id == currentTranslationId) return t;
  }
  return null;
}
