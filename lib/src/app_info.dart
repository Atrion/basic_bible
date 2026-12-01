/// Build metadata. The release workflow passes the version with
/// `--dart-define=APP_VERSION=0.07`; local builds leave it empty.
const String appVersion = String.fromEnvironment('APP_VERSION');

/// Where the source for this app lives.
const String appRepositoryUrl = 'https://github.com/Atrion/basic_bible';
const String originalProjectUrl = 'https://github.com/PopGTN/basic_bible';
const String publisherUrl = 'https://fromgravelhill.ca/';

/// The Hymns tab sits between Bible and Settings on the bottom bar.
///
/// The two bundled hymn books (BHB and NBHB) are copyrighted works that the
/// original author has publisher permission for, so this build does not bundle
/// them: the tab works with hymn books the user imports or downloads. Bundling
/// them needs the publisher's permission for From Gravel Hill Bible.
const bool kShowHymnsTab = true;
