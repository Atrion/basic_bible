Hymn books that ship inside the app (`<id>.json.gz`) go here: BHB, NBHB and
GHB. They are downloaded, not committed: every build workflow and `make
hymnals` run `dart run tool/hymnals/fetch_hymnals.dart`, which gets them from
the From Gravel Hill hymn site's catalog
(https://hymns.fromgravelhill.ca/bible-repo/index.json) and checks each file's
size and SHA-256. Without them the app simply has no bundled hymn books.
