import 'dart:async';
import 'dart:convert';
import 'dart:io';

typedef SearchProgressCallback =
    void Function(int completedRequests, int plannedRequests, String keyword);

class SearchRequest {
  const SearchRequest({
    required this.keywords,
    required this.location,
    required this.strictTitle,
    required this.resultCap,
  });

  final List<String> keywords;
  final String location;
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

class _FetchOutcome {
  const _FetchOutcome.success(this.keyword, this.page) : error = null;
  const _FetchOutcome.failure(this.keyword, this.error) : page = null;

  final String keyword;
  final _SearchPage? page;
  final Object? error;
}

class JobstreetScraper {
  static const _searchUrl = 'https://my.jobstreet.com/jobs';
  static const _maxPagesPerKeyword = 5;

  Future<SearchResult> search(
    SearchRequest request, {
    SearchProgressCallback? onProgress,
  }) async {
    final keywords = _cleanKeywords(request.keywords);
    if (keywords.isEmpty) {
      throw const FormatException('Add at least one job title keyword.');
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25)
      ..idleTimeout = const Duration(seconds: 20)
      ..userAgent =
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
          'AppleWebKit/537.36 JobScoutMY/1.0';

    final jobsById = <String, JobListing>{};
    final pagesByKeyword = {
      for (final keyword in keywords) keyword: _maxPagesPerKeyword,
    };
    final warnings = <String>[];
    var successfulRequests = 0;
    var failedRequests = 0;
    var completedRequests = 0;
    final oldestAllowed = DateTime.now().toUtc().subtract(
      const Duration(days: 3),
    );

    try {
      for (
        var pageNumber = 1;
        pageNumber <= _maxPagesPerKeyword &&
            jobsById.length < request.resultCap;
        pageNumber += 1
      ) {
        final activeKeywords = keywords
            .where((keyword) => pageNumber <= (pagesByKeyword[keyword] ?? 0))
            .toList();
        if (activeKeywords.isEmpty) break;

        for (
          var batchStart = 0;
          batchStart < activeKeywords.length;
          batchStart += 3
        ) {
          final batch = activeKeywords.skip(batchStart).take(3).toList();
          final outcomes = await Future.wait(
            batch.map(
              (keyword) => _safeFetch(
                client,
                keyword: keyword,
                location: request.location.trim(),
                pageNumber: pageNumber,
              ),
            ),
          );

          for (final outcome in outcomes) {
            completedRequests += 1;
            onProgress?.call(
              completedRequests,
              keywords.length * _maxPagesPerKeyword,
              outcome.keyword,
            );

            if (outcome.page == null) {
              failedRequests += 1;
              pagesByKeyword[outcome.keyword] = pageNumber - 1;
              warnings.add(
                '${outcome.keyword}: ${_friendlyError(outcome.error)}',
              );
              continue;
            }

            successfulRequests += 1;
            pagesByKeyword[outcome.keyword] = outcome.page!.totalPages
                .clamp(1, _maxPagesPerKeyword)
                .toInt();

            for (final rawJob in outcome.page!.jobs) {
              final listingDateText = _string(rawJob['listingDate']);
              final title = _string(rawJob['title']);
              if (listingDateText.isEmpty || title.isEmpty) continue;

              final listingDate = DateTime.tryParse(listingDateText);
              if (listingDate == null ||
                  listingDate.toUtc().isBefore(oldestAllowed)) {
                continue;
              }
              if (request.strictTitle && !_titleMatches(title, keywords)) {
                continue;
              }

              final job = _toJob(rawJob, outcome.keyword, listingDate);
              if (job == null) continue;
              final existing = jobsById[job.id];
              if (existing == null) {
                jobsById[job.id] = job;
              } else if (!existing.matchedKeywords.contains(outcome.keyword)) {
                existing.matchedKeywords.add(outcome.keyword);
              }
            }
          }

          if (jobsById.length >= request.resultCap) break;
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
      ..sort((a, b) => b.listingDate.compareTo(a.listingDate));

    return SearchResult(
      jobs: jobs.take(request.resultCap).toList(),
      completedAt: DateTime.now(),
      successfulRequests: successfulRequests,
      failedRequests: failedRequests,
      warnings: warnings,
    );
  }

  Future<_FetchOutcome> _safeFetch(
    HttpClient client, {
    required String keyword,
    required String location,
    required int pageNumber,
  }) async {
    try {
      return _FetchOutcome.success(
        keyword,
        await _fetchPage(
          client,
          keyword: keyword,
          location: location,
          pageNumber: pageNumber,
        ),
      );
    } catch (error) {
      return _FetchOutcome.failure(keyword, error);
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
      'daterange': '3',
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
  ) {
    final id = _string(raw['id']);
    final title = _string(raw['title']);
    if (id.isEmpty || title.isEmpty) return null;

    final employer = _map(raw['employer']);
    final locations = _list(raw['locations'])
        .map(_map)
        .whereType<Map<String, dynamic>>()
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
    return unique.values.take(12).toList();
  }

  bool _titleMatches(String title, List<String> keywords) {
    final normalTitle = _normalise(title);
    return keywords.any((keyword) => normalTitle.contains(_normalise(keyword)));
  }

  String _normalise(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9+#.]+'), ' ').trim();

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
