/// Build metadata. The release workflow passes the version with
/// `--dart-define=APP_VERSION=0.07`; local builds leave it empty.
const String appVersion = String.fromEnvironment('APP_VERSION');

/// Where the source for this app lives.
const String appRepositoryUrl = 'https://github.com/Atrion/basic_bible';
const String originalProjectUrl = 'https://github.com/PopGTN/basic_bible';
const String publisherUrl = 'https://fromgravelhill.ca/';

/// The Hymns tab (from the original project) is built in but hidden: its
/// bundled hymn books are copyrighted works the original author has publisher
/// permission for, which this app does not. Set to true only once From Gravel
/// Hill Enterprises has its own hymn content or permission.
const bool kShowHymnsTab = false;
