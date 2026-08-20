import 'dart:async';
import 'dart:convert';
import 'dart:io';

typedef SearchProgressCallback =
    void Function(int completedRequests, int plannedRequests, String keyword);

class SearchRequest {
  const SearchRequest({
    required this.keywords,
    required this.locations,
    this.excludedLocations = const [],
    required this.strictTitle,
    required this.resultCap,
  });

  final List<String> keywords;
  final List<String> locations;
  final List<String> excludedLocations;
  final bool strictTitle;
  final int resultCap;
}

class JobListing {
  JobListing({
    required this.id,
    required this.title,
    required this.company,
    required this.location,
    required this.salary,
    required this.teaser,
    required this.listingDate,
    required this.listingDateDisplay,
    required this.workType,
    required this.arrangement,
    required this.classification,
    required this.url,
    required this.matchedKeywords,
    this.relevanceScore = 0,
    this.relevanceLabel = 'Relevant match',
  });

  final String id;
  final String title;
  final String company;
  final String location;
  final String salary;
  final String teaser;
  final DateTime listingDate;
  final String listingDateDisplay;
  final String workType;
  final String arrangement;
  final String classification;
  final String url;
  final List<String> matchedKeywords;
  int relevanceScore;
  String relevanceLabel;

  String relativeAge({DateTime? now}) {
    final current = (now ?? DateTime.now()).toUtc();
    var age = current.difference(listingDate.toUtc());
    if (age.isNegative) age = Duration.zero;

    if (age.inSeconds < 5) return 'Just now';
    if (age.inSeconds < 15) return 'A few seconds ago';
    if (age.inMinutes < 1) return '${age.inSeconds} seconds ago';
    if (age.inMinutes == 1) return '1 minute ago';
    if (age.inHours < 1) return '${age.inMinutes} minutes ago';
    if (age.inHours == 1) return '1 hour ago';
    if (age.inDays < 1) return '${age.inHours} hours ago';
    if (age.inDays == 1) return '1 day ago';
    return '${age.inDays} days ago';
  }

  String get malaysiaDateTimeDisplay {
    final malaysia = listingDate.toUtc().add(const Duration(hours: 8));
    final hour = malaysia.hour % 12 == 0 ? 12 : malaysia.hour % 12;
    final minute = malaysia.minute.toString().padLeft(2, '0');
    final period = malaysia.hour < 12 ? 'AM' : 'PM';
    return '${malaysia.day.toString().padLeft(2, '0')}/'
        '${malaysia.month.toString().padLeft(2, '0')} '
        '$hour:$minute $period';
  }
}

/// Applies a global result cap without allowing busy keywords to crowd out
/// every match from a quieter keyword.
List<JobListing> capListingsWithKeywordCoverage(
  List<JobListing> sortedJobs,
  List<String> keywords,
  int resultCap,
) {
  if (resultCap <= 0 || sortedJobs.isEmpty) return const [];
  if (sortedJobs.length <= resultCap) return List.of(sortedJobs);

  final selectedIds = <String>{};
  final selected = <JobListing>[];
  final coveredKeywords = <String>{};

  for (final keyword in keywords) {
    final normalKeyword = keyword.trim().toLowerCase();
    if (normalKeyword.isEmpty || coveredKeywords.contains(normalKeyword)) {
      continue;
    }
    for (final job in sortedJobs) {
      final matched = job.matchedKeywords
          .map((value) => value.trim().toLowerCase())
          .toSet();
      if (!matched.contains(normalKeyword)) continue;
      if (selectedIds.add(job.id)) selected.add(job);
      coveredKeywords.addAll(matched);
      break;
    }
    if (selected.length >= resultCap) break;
  }

  for (final job in sortedJobs) {
    if (selected.length >= resultCap) break;
    if (selectedIds.add(job.id)) selected.add(job);
  }

  final originalOrder = {
    for (var index = 0; index < sortedJobs.length; index++)
      sortedJobs[index].id: index,
  };
  selected.sort(
    (a, b) => (originalOrder[a.id] ?? 0).compareTo(originalOrder[b.id] ?? 0),
  );
  return selected;
}

class ListingMatch {
  const ListingMatch({required this.score, required this.label});

  final int score;
  final String label;
}

/// Applies the local quality checks that sit on top of JobStreet's search.
///
/// JobStreet remains the source of the listings, but this policy prevents a
/// result from another country from slipping through and distinguishes direct
/// keyword matches from closely related roles.
class ListingMatchPolicy {
  const ListingMatchPolicy();

  static const _wholeMalaysiaNames = {
    '',
    'malaysia',
    'all malaysia',
    'whole malaysia',
    'whole of malaysia',
    'entire malaysia',
    'across malaysia',
    'nationwide',
    'nationwide malaysia',
  };

  static const _ignoredKeywordWords = {
    'a',
    'an',
    'and',
    'for',
    'job',
    'jobs',
    'junior',
    'lead',
    'of',
    'position',
    'role',
    'senior',
    'the',
  };

  static const _relatedWordGroups = [
    {
      'android',
      'app',
      'application',
      'coder',
      'coding',
      'dart',
      'develop',
      'developer',
      'development',
      'engineer',
      'engineering',
      'flutter',
      'frontend',
      'backend',
      'fullstack',
      'ios',
      'kotlin',
      'mobile',
      'programmer',
      'programming',
      'react',
      'software',
      'swift',
      'web',
    },
    {
      'architect',
      'architecture',
      'consultant',
      'consulting',
      'implementation',
      'solution',
      'solutions',
      'systems',
    },
    {
      'analysis',
      'analyst',
      'analytics',
      'business',
      'data',
      'intelligence',
      'reporting',
    },
    {
      'account',
      'accountant',
      'accounting',
      'audit',
      'auditor',
      'finance',
      'financial',
    },
    {
      'advertising',
      'brand',
      'campaign',
      'content',
      'digital',
      'marketing',
      'seo',
      'social',
    },
    {'account', 'business', 'customer', 'sales', 'selling'},
    {'designer', 'design', 'graphic', 'product', 'ui', 'ux'},
    {
      'hr',
      'human',
      'people',
      'recruiter',
      'recruiting',
      'recruitment',
      'resources',
      'talent',
    },
  ];

  bool isVerifiedMalaysiaListing(Map<String, dynamic> raw) =>
      _malaysiaLocations(raw).isNotEmpty;

  bool matchesRequestedLocation(
    Map<String, dynamic> raw,
    String requestedLocation,
  ) {
    final requested = _normalise(requestedLocation);
    if (_wholeMalaysiaNames.contains(requested)) {
      return isVerifiedMalaysiaListing(raw);
    }

    final requestedWords = _tokens(requestedLocation)
        .where((word) => word != 'malaysia' && word != 'all' && word != 'whole')
        .toSet();
    if (requestedWords.isEmpty) return isVerifiedMalaysiaListing(raw);

    final locationWords = <String>{};
    for (final location in _malaysiaLocations(raw)) {
      locationWords.addAll(_tokens('${location['label'] ?? ''}'));
      final hierarchy = location['seoHierarchy'];
      if (hierarchy is List) {
        for (final item in hierarchy) {
          if (item is Map) {
            locationWords.addAll(_tokens('${item['contextualName'] ?? ''}'));
          }
        }
      }
    }
    return requestedWords.every(locationWords.contains);
  }

  String locationForJobStreet(String requestedLocation) {
    final requested = _normalise(requestedLocation);
    return _wholeMalaysiaNames.contains(requested)
        ? ''
        : requestedLocation.trim();
  }

  ListingMatch? assessRelevance(
    Map<String, dynamic> raw,
    String keyword, {
    required bool strictTitle,
  }) {
    final normalKeyword = _normalise(keyword);
    if (normalKeyword.isEmpty) return null;

    final title = _normalise('${raw['title'] ?? ''}');
    final titleWords = _tokens(title);
    final keywordWords = _tokens(
      keyword,
    ).where((word) => !_ignoredKeywordWords.contains(word)).toSet();
    if (keywordWords.isEmpty) keywordWords.addAll(_tokens(keyword));

    if (_containsPhrase(title, normalKeyword)) {
      return const ListingMatch(score: 100, label: 'Exact title match');
    }
    if (keywordWords.isNotEmpty && keywordWords.every(titleWords.contains)) {
      return const ListingMatch(score: 94, label: 'Strong title match');
    }

    if (strictTitle) return null;

    final supportingText = _supportingText(raw);
    final supportingWords = _tokens(supportingText);
    final allWords = {...titleWords, ...supportingWords};
    final directTitleHits = keywordWords.intersection(titleWords).length;

    if (directTitleHits > 0) {
      return const ListingMatch(score: 84, label: 'Related title match');
    }
    if (_containsPhrase(supportingText, normalKeyword) ||
        (keywordWords.isNotEmpty && keywordWords.every(allWords.contains))) {
      return const ListingMatch(score: 76, label: 'Keyword in job details');
    }
    if (keywordWords.intersection(supportingWords).isNotEmpty) {
      return const ListingMatch(score: 68, label: 'Related keyword match');
    }

    final relatedWords = _relatedWordsFor(keywordWords);
    if (relatedWords.intersection(titleWords).isNotEmpty) {
      return const ListingMatch(score: 60, label: 'Related role');
    }
    if (relatedWords.intersection(supportingWords).isNotEmpty) {
      return const ListingMatch(score: 52, label: 'Related job details');
    }
    return null;
  }

  List<Map<String, dynamic>> _malaysiaLocations(Map<String, dynamic> raw) {
    final rawLocations = raw['locations'];
    if (rawLocations is! List) return const [];
    return rawLocations
        .whereType<Map>()
        .map((value) => value.map((key, item) => MapEntry('$key', item)))
        // The country code is deliberately the only nationwide allow-list.
        // This covers every Malaysian state, federal territory, city, and
        // district without accidentally omitting smaller locations.
        .where(
          (location) =>
              '${location['countryCode'] ?? ''}'.toUpperCase() == 'MY',
        )
        .toList();
  }

  String _supportingText(Map<String, dynamic> raw) {
    final parts = <String>['${raw['teaser'] ?? ''}', '${raw['roleId'] ?? ''}'];
    final bullets = raw['bulletPoints'];
    if (bullets is List) parts.addAll(bullets.map((item) => '$item'));
    final classifications = raw['classifications'];
    if (classifications is List) {
      for (final item in classifications.whereType<Map>()) {
        for (final key in const ['classification', 'subclassification']) {
          final value = item[key];
          if (value is Map) parts.add('${value['description'] ?? ''}');
        }
      }
    }
    return _normalise(parts.join(' '));
  }

  Set<String> _relatedWordsFor(Set<String> keywordWords) {
    final related = <String>{};
    for (final group in _relatedWordGroups) {
      if (group.intersection(keywordWords).isNotEmpty) related.addAll(group);
    }
    related.removeAll(keywordWords);
    return related;
  }

  bool _containsPhrase(String value, String phrase) =>
      ' $value '.contains(' $phrase ');

  Set<String> _tokens(String value) =>
      _normalise(value).split(' ').where((word) => word.length > 1).toSet();

  String _normalise(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'\bpulau pinang\b'), 'penang')
      .replaceAll(RegExp(r'\bmalacca\b'), 'melaka')
      .replaceAll(RegExp(r'\bulu\b'), 'hulu')
      .replaceAll(RegExp(r'[^a-z0-9+#.]+'), ' ')
      .trim();
}

class SearchResult {
  const SearchResult({
    required this.jobs,
    required this.completedAt,
    required this.successfulRequests,
    required this.failedRequests,
    required this.warnings,
  });

  final List<JobListing> jobs;
  final DateTime completedAt;
  final int successfulRequests;
  final int failedRequests;
  final List<String> warnings;
}

class _SearchPage {
  const _SearchPage({required this.jobs, required this.totalPages});

  final List<Map<String, dynamic>> jobs;
  final int totalPages;
}

class _SearchTarget {
  const _SearchTarget({required this.keyword, required this.location});

  final String keyword;
  final String location;

  String get key => '${keyword.toLowerCase()}|${location.toLowerCase()}';
  String get progressLabel =>
      location.isEmpty ? keyword : '$keyword · $location';
}

class _FetchOutcome {
  const _FetchOutcome.success(this.target, this.page) : error = null;
  const _FetchOutcome.failure(this.target, this.error) : page = null;

  final _SearchTarget target;
  final _SearchPage? page;
  final Object? error;
}

class JobstreetScraper {
  static const _searchUrl = 'https://my.jobstreet.com/jobs';
  static const _maxPagesPerKeyword = 5;
  static const maxKeywords = 30;
  static const lookbackDays = 7;

  final _matchPolicy = const ListingMatchPolicy();

  Future<SearchResult> search(
    SearchRequest request, {
    SearchProgressCallback? onProgress,
  }) async {
    final keywords = _cleanKeywords(request.keywords);
    if (keywords.isEmpty) {
      throw const FormatException('Add at least one job title keyword.');
    }
    final locations = _cleanLocations(request.locations);
    final excludedLocations = _cleanExcludedLocations(
      request.excludedLocations,
    );
    final targets = [
      for (final location in locations)
        for (final keyword in keywords)
          _SearchTarget(keyword: keyword, location: location),
    ];

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25)
      ..idleTimeout = const Duration(seconds: 20)
      ..userAgent =
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
          'AppleWebKit/537.36 JobScoutMY/1.0';

    final jobsById = <String, JobListing>{};
    final pagesByTarget = {
      for (final target in targets) target.key: _maxPagesPerKeyword,
    };
    final warnings = <String>[];
    var successfulRequests = 0;
    var failedRequests = 0;
    var completedRequests = 0;
    final oldestAllowed = DateTime.now().toUtc().subtract(
      const Duration(days: lookbackDays),
    );

    try {
      for (
        var pageNumber = 1;
        pageNumber <= _maxPagesPerKeyword &&
            jobsById.length < request.resultCap;
        pageNumber += 1
      ) {
        final activeTargets = targets
            .where((target) => pageNumber <= (pagesByTarget[target.key] ?? 0))
            .toList();
        if (activeTargets.isEmpty) break;

        for (
          var batchStart = 0;
          batchStart < activeTargets.length;
          batchStart += 3
        ) {
          final batch = activeTargets.skip(batchStart).take(3).toList();
          final outcomes = await Future.wait(
            batch.map(
              (target) =>
                  _safeFetch(client, target: target, pageNumber: pageNumber),
            ),
          );

          for (final outcome in outcomes) {
            completedRequests += 1;
            onProgress?.call(
              completedRequests,
              targets.length * _maxPagesPerKeyword,
              outcome.target.progressLabel,
            );

            if (outcome.page == null) {
              failedRequests += 1;
              pagesByTarget[outcome.target.key] = pageNumber - 1;
              warnings.add(
                '${outcome.target.progressLabel}: '
                '${_friendlyError(outcome.error)}',
              );
              continue;
            }

            successfulRequests += 1;
            pagesByTarget[outcome.target.key] = outcome.page!.totalPages
                .clamp(1, _maxPagesPerKeyword)
                .toInt();

            for (final rawJob in outcome.page!.jobs) {
              final listingDateText = _string(rawJob['listingDate']);
              final title = _string(rawJob['title']);
              if (listingDateText.isEmpty || title.isEmpty) continue;

              if (!_matchPolicy.matchesRequestedLocation(
                rawJob,
                outcome.target.location,
              )) {
                continue;
              }
              if (excludedLocations.any(
                (location) =>
                    _matchPolicy.matchesRequestedLocation(rawJob, location),
              )) {
                continue;
              }

              final listingDate = DateTime.tryParse(listingDateText);
              if (listingDate == null ||
                  listingDate.toUtc().isBefore(oldestAllowed)) {
                continue;
              }
              final relevance = _matchPolicy.assessRelevance(
                rawJob,
                outcome.target.keyword,
                strictTitle: request.strictTitle,
              );
              if (relevance == null) continue;

              final job = _toJob(
                rawJob,
                outcome.target.keyword,
                listingDate,
                relevance,
              );
              if (job == null) continue;
              final existing = jobsById[job.id];
              if (existing == null) {
                jobsById[job.id] = job;
              } else {
                if (!existing.matchedKeywords.contains(
                  outcome.target.keyword,
                )) {
                  existing.matchedKeywords.add(outcome.target.keyword);
                }
                if (job.relevanceScore > existing.relevanceScore) {
                  existing.relevanceScore = job.relevanceScore;
                  existing.relevanceLabel = job.relevanceLabel;
                }
              }
            }
          }

          // Always give every keyword its first page before applying the cap.
          // Otherwise a busy early keyword can fill the cap and prevent later
          // keywords from being searched at all.
          if (pageNumber > 1 && jobsById.length >= request.resultCap) break;
        }
      }
    } finally {
      client.close(force: true);
    }

    if (successfulRequests == 0) {
      throw const HttpException(
        'JobStreet did not return readable results. Please wait a moment and try again.',
      );
    }

    final jobs = jobsById.values.toList()
      ..sort((a, b) {
        final postedTime = b.listingDate.compareTo(a.listingDate);
        return postedTime != 0
            ? postedTime
            : b.relevanceScore.compareTo(a.relevanceScore);
      });

    return SearchResult(
      jobs: capListingsWithKeywordCoverage(jobs, keywords, request.resultCap),
      completedAt: DateTime.now(),
      successfulRequests: successfulRequests,
      failedRequests: failedRequests,
      warnings: warnings,
    );
  }

  Future<_FetchOutcome> _safeFetch(
    HttpClient client, {
    required _SearchTarget target,
    required int pageNumber,
  }) async {
    try {
      return _FetchOutcome.success(
        target,
        await _fetchPage(
          client,
          keyword: target.keyword,
          location: target.location,
          pageNumber: pageNumber,
        ),
      );
    } catch (error) {
      return _FetchOutcome.failure(target, error);
    }
  }

  Future<_SearchPage> _fetchPage(
    HttpClient client, {
    required String keyword,
    required String location,
    required int pageNumber,
  }) async {
    final parameters = <String, String>{
      'keywords': keyword,
      'daterange': '$lookbackDays',
      'sortmode': 'ListedDate',
      if (location.isNotEmpty) 'where': location,
      if (pageNumber > 1) 'page': '$pageNumber',
    };
    final uri = Uri.parse(_searchUrl).replace(queryParameters: parameters);
    final request = await client
        .getUrl(uri)
        .timeout(const Duration(seconds: 30));
    request.headers.set(
      HttpHeaders.acceptHeader,
      'text/html,application/xhtml+xml',
    );
    request.headers.set(HttpHeaders.acceptLanguageHeader, 'en-MY,en;q=0.9');

    final response = await request.close().timeout(const Duration(seconds: 30));
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      throw HttpException(
        'JobStreet returned status ${response.statusCode}.',
        uri: uri,
      );
    }

    final html = await utf8.decoder
        .bind(response)
        .join()
        .timeout(const Duration(seconds: 45));
    final state = _extractReduxState(html);
    final results = _map(state['results']);
    final resultData = _map(results?['results']);
    final rawJobs = _list(
      resultData?['jobs'],
    ).map(_map).whereType<Map<String, dynamic>>().toList();
    final totalPages = _integer(results?['totalPages'], fallback: 1);

    return _SearchPage(jobs: rawJobs, totalPages: totalPages);
  }

  Map<String, dynamic> _extractReduxState(String html) {
    const marker = 'window.SEEK_REDUX_DATA';
    final markerIndex = html.indexOf(marker);
    if (markerIndex < 0) {
      throw const FormatException('JobStreet search data was not found.');
    }
    final start = html.indexOf('{', markerIndex + marker.length);
    if (start < 0) {
      throw const FormatException('JobStreet search data was incomplete.');
    }

    var depth = 0;
    var inString = false;
    var escaped = false;
    for (var index = start; index < html.length; index += 1) {
      final character = html[index];
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (character == r'\') {
          escaped = true;
        } else if (character == '"') {
          inString = false;
        }
        continue;
      }
      if (character == '"') {
        inString = true;
      } else if (character == '{') {
        depth += 1;
      } else if (character == '}') {
        depth -= 1;
        if (depth == 0) {
          final decoded = jsonDecode(html.substring(start, index + 1));
          if (decoded is Map<String, dynamic>) return decoded;
          throw const FormatException('JobStreet search data was invalid.');
        }
      }
    }
    throw const FormatException('JobStreet search data ended unexpectedly.');
  }

  JobListing? _toJob(
    Map<String, dynamic> raw,
    String keyword,
    DateTime listingDate,
    ListingMatch relevance,
  ) {
    final id = _string(raw['id']);
    final title = _string(raw['title']);
    if (id.isEmpty || title.isEmpty) return null;

    final employer = _map(raw['employer']);
    final locations = _list(raw['locations'])
        .map(_map)
        .whereType<Map<String, dynamic>>()
        .where(
          (location) => _string(location['countryCode']).toUpperCase() == 'MY',
        )
        .map((location) => _string(location['label']))
        .where((label) => label.isNotEmpty)
        .join(' · ');
    final workTypes = _list(
      raw['workTypes'],
    ).map(_string).where((value) => value.isNotEmpty).join(', ');
    final arrangements = _map(raw['workArrangements']);
    final arrangementData = _list(arrangements?['data']);
    final firstArrangement = arrangementData.isEmpty
        ? null
        : _map(arrangementData.first);
    final arrangementLabel = _map(firstArrangement?['label']);
    final classifications = _list(raw['classifications']);
    final firstClassification = classifications.isEmpty
        ? null
        : _map(classifications.first);
    final subclassification = _map(firstClassification?['subclassification']);
    final classification = _map(firstClassification?['classification']);

    return JobListing(
      id: id,
      title: title,
      company: _string(raw['companyName']).isNotEmpty
          ? _string(raw['companyName'])
          : _string(employer?['name']),
      location: locations.isEmpty ? 'Malaysia' : locations,
      salary: _string(raw['salaryLabel']),
      teaser: _string(raw['teaser']),
      listingDate: listingDate,
      listingDateDisplay: _string(raw['listingDateDisplay']).isEmpty
          ? 'Today'
          : _string(raw['listingDateDisplay']),
      workType: workTypes,
      arrangement: _string(arrangements?['displayText']).isNotEmpty
          ? _string(arrangements?['displayText'])
          : _string(arrangementLabel?['text']),
      classification: _string(subclassification?['description']).isNotEmpty
          ? _string(subclassification?['description'])
          : _string(classification?['description']),
      url: 'https://my.jobstreet.com/job/${Uri.encodeComponent(id)}',
      matchedKeywords: [keyword],
      relevanceScore: relevance.score,
      relevanceLabel: relevance.label,
    );
  }

  List<String> _cleanKeywords(List<String> values) {
    final unique = <String, String>{};
    for (final value in values) {
      final clean = value.trim();
      if (clean.isEmpty) continue;
      final limited = clean.length > 60 ? clean.substring(0, 60) : clean;
      unique[limited.toLowerCase()] = limited;
    }
    return unique.values.take(maxKeywords).toList();
  }

  List<String> _cleanLocations(List<String> values) {
    final unique = <String, String>{};
    for (final value in values) {
      final clean = _matchPolicy.locationForJobStreet(value);
      if (clean.isEmpty) return const [''];
      unique.putIfAbsent(clean.toLowerCase(), () => clean);
    }
    return unique.isEmpty ? const [''] : unique.values.take(8).toList();
  }

  List<String> _cleanExcludedLocations(List<String> values) {
    final unique = <String, String>{};
    for (final value in values) {
      final clean = _matchPolicy.locationForJobStreet(value);
      if (clean.isEmpty) continue;
      unique.putIfAbsent(clean.toLowerCase(), () => clean);
    }
    return unique.values.toList();
  }

  String _friendlyError(Object? error) {
    if (error is TimeoutException) return 'The request timed out.';
    if (error is SocketException) return 'The network connection failed.';
    if (error is HttpException) return error.message;
    if (error is FormatException) return error.message;
    return 'The search could not be read.';
  }

  Map<String, dynamic>? _map(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return value.map((key, item) => MapEntry('$key', item));
    return null;
  }

  List<dynamic> _list(Object? value) => value is List ? value : const [];

  String _string(Object? value) => value == null ? '' : '$value'.trim();

  int _integer(Object? value, {required int fallback}) {
    if (value is int) return value;
    return int.tryParse('$value') ?? fallback;
  }
}
