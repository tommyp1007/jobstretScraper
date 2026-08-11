import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'jobstreet_scraper.dart';

void main() {
  runApp(const JobScoutApp());
}

class AppColors {
  static const ink = Color(0xFF142A2A);
  static const muted = Color(0xFF657572);
  static const paper = Color(0xFFF5F2E9);
  static const surface = Color(0xFFFFFDF7);
  static const line = Color(0xFFD9DED7);
  static const mint = Color(0xFFDFF5DC);
  static const lime = Color(0xFFD9F053);
  static const coral = Color(0xFFF26B4F);
  static const teal = Color(0xFF1F6B65);
  static const deep = Color(0xFF0B3A36);
}

class JobScoutApp extends StatelessWidget {
  const JobScoutApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JobScout MY',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Segoe UI',
        scaffoldBackgroundColor: AppColors.paper,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.teal,
          primary: AppColors.deep,
          secondary: AppColors.coral,
          surface: AppColors.surface,
        ),
        textSelectionTheme: const TextSelectionThemeData(
          cursorColor: AppColors.coral,
          selectionColor: Color(0x55F26B4F),
        ),
      ),
      home: const JobScoutHome(),
    );
  }
}

class JobScoutHome extends StatefulWidget {
  const JobScoutHome({super.key});

  @override
  State<JobScoutHome> createState() => _JobScoutHomeState();
}

class _JobScoutHomeState extends State<JobScoutHome> {
  static const _defaultKeywords = [
    'Solutions Developer',
    'Developer',
    'Mobile',
    'Mobile Developer',
    'Software',
    'Software Engineer',
    'Android',
    'Flutter',
    'Swift Developer',
  ];
  static const _pageSize = 100;

  final _keywordController = TextEditingController();
  final _locationController = TextEditingController();
  final _filterController = TextEditingController();
  final _scraper = JobstreetScraper();

  List<String> _keywords = [..._defaultKeywords];
  SearchResult? _result;
  bool _strictTitle = true;
  int _resultCap = 100;
  bool _searching = false;
  String _error = '';
  String _progress = '';
  String _arrangement = 'All';
  int _page = 1;
  Timer? _ageTicker;

  @override
  void initState() {
    super.initState();
    _ageTicker = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && _result != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _ageTicker?.cancel();
    _keywordController.dispose();
    _locationController.dispose();
    _filterController.dispose();
    super.dispose();
  }

  List<JobListing> get _filteredJobs {
    final needle = _filterController.text.trim().toLowerCase();
    return (_result?.jobs ?? []).where((job) {
      final matchesText =
          needle.isEmpty ||
          [
            job.title,
            job.company,
            job.location,
            job.salary,
            job.classification,
          ].join(' ').toLowerCase().contains(needle);
      final matchesArrangement =
          _arrangement == 'All' ||
          job.arrangement.toLowerCase().contains(_arrangement.toLowerCase());
      return matchesText && matchesArrangement;
    }).toList();
  }

  int get _pageCount =>
      (_filteredJobs.length / _pageSize).ceil().clamp(1, 999).toInt();

  List<JobListing> get _visibleJobs {
    final start = (_page - 1) * _pageSize;
    if (start >= _filteredJobs.length) return const [];
    return _filteredJobs.skip(start).take(_pageSize).toList();
  }

  void _addKeyword() {
    final value = _keywordController.text.trim();
    if (value.isEmpty ||
        _keywords.any(
          (keyword) => keyword.toLowerCase() == value.toLowerCase(),
        )) {
      _keywordController.clear();
      return;
    }
    if (_keywords.length >= 12) {
      _showMessage('A maximum of 12 keywords is supported.');
      return;
    }
    setState(() {
      _keywords.add(value);
      _keywordController.clear();
    });
  }

  Future<void> _runSearch() async {
    if (_keywords.isEmpty) {
      setState(() => _error = 'Add at least one job keyword before searching.');
      return;
    }

    setState(() {
      _searching = true;
      _error = '';
      _progress = 'Preparing your search…';
      _result = null;
      _filterController.clear();
      _arrangement = 'All';
      _page = 1;
    });

    try {
      final result = await _scraper.search(
        SearchRequest(
          keywords: _keywords,
          location: _locationController.text,
          strictTitle: _strictTitle,
          resultCap: _resultCap,
        ),
        onProgress: (completed, total, keyword) {
          if (!mounted) return;
          setState(() {
            _progress = 'Checked $completed pages · finishing “$keyword”';
          });
        },
      );
      if (!mounted) return;
      setState(() => _result = result);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is HttpException
            ? error.message
            : error is FormatException
            ? error.message
            : 'The JobStreet search could not be completed. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _openJob(JobListing job) async {
    try {
      await Process.run('rundll32.exe', [
        'url.dll,FileProtocolHandler',
        job.url,
      ]);
    } catch (_) {
      _showMessage('Windows could not open the job link.');
    }
  }

  Future<void> _exportCsv() async {
    final jobs = _filteredJobs;
    if (jobs.isEmpty) return;
    final profile = Platform.environment['USERPROFILE'];
    if (profile == null || profile.isEmpty) {
      _showMessage('The Windows Downloads folder could not be found.');
      return;
    }

    final downloads = Directory('$profile${Platform.pathSeparator}Downloads');
    await downloads.create(recursive: true);
    final date = DateTime.now().toIso8601String().substring(0, 10);
    var file = File(
      '${downloads.path}${Platform.pathSeparator}jobstreet-developer-jobs-$date.csv',
    );
    if (await file.exists()) {
      final time = DateTime.now().millisecondsSinceEpoch;
      file = File(
        '${downloads.path}${Platform.pathSeparator}jobstreet-developer-jobs-$date-$time.csv',
      );
    }

    final rows = <List<String>>[
      [
        'Job title',
        'Company',
        'Location',
        'Salary',
        'Work type',
        'Arrangement',
        'Posted age',
        'Posted time (Malaysia)',
        'Matched keywords',
        'JobStreet URL',
      ],
      ...jobs.map(
        (job) => [
          job.title,
          job.company,
          job.location,
          job.salary,
          job.workType,
          job.arrangement,
          job.relativeAge(),
          job.malaysiaDateTimeDisplay,
          job.matchedKeywords.join(' | '),
          job.url,
        ],
      ),
    ];
    final csv = rows.map((row) => row.map(_csvCell).join(',')).join('\r\n');
    await file.writeAsString('\uFEFF$csv', flush: true);
    await Process.run('explorer.exe', ['/select,${file.path}']);
    _showMessage('CSV saved to your Downloads folder.');
  }

  String _csvCell(String value) {
    final safe = RegExp(r'^[=+\-@]').hasMatch(value) ? "'$value" : value;
    return '"${safe.replaceAll('"', '""')}"';
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth < 1080
                      ? 1080.0
                      : constraints.maxWidth;
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: width,
                      height: constraints.maxHeight,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: AppColors.line),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x18142A2A),
                                blurRadius: 34,
                                offset: Offset(0, 12),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(21),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 370,
                                  child: _buildSearchPanel(),
                                ),
                                Expanded(child: _buildResultsPanel()),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      height: 74,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.deep,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(19),
                topRight: Radius.circular(19),
                bottomRight: Radius.circular(19),
                bottomLeft: Radius.circular(7),
              ),
            ),
            child: const Text(
              'JS',
              style: TextStyle(
                color: AppColors.lime,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 11),
          const Text(
            'JobScout ',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
            ),
          ),
          const Text(
            'MY',
            style: TextStyle(
              color: AppColors.coral,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
            ),
          ),
          const Spacer(),
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Color(0xFF50A56A),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 9),
          const Text(
            'PUBLIC LISTINGS · MALAYSIA · WINDOWS APP',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchPanel() {
    return ColoredBox(
      color: AppColors.deep,
      child: ListView(
        padding: const EdgeInsets.all(26),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Eyebrow('SEARCH SETUP'),
                    SizedBox(height: 7),
                    Text(
                      'What are you looking for?',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () =>
                    setState(() => _keywords = [..._defaultKeywords]),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0x99FFFFFF),
                  textStyle: const TextStyle(fontSize: 10),
                ),
                child: const Text('Reset'),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 22),
            child: Divider(color: Color(0x25FFFFFF), height: 1),
          ),
          const _FieldLabel('Job title keywords'),
          const SizedBox(height: 5),
          const Text(
            'Each term is searched, then duplicate jobs are removed.',
            style: TextStyle(color: Color(0x88FFFFFF), fontSize: 10),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 7,
            children: _keywords
                .map(
                  (keyword) => InputChip(
                    label: Text(keyword),
                    onDeleted: () => setState(() => _keywords.remove(keyword)),
                    deleteIcon: const Icon(Icons.close, size: 13),
                    labelStyle: const TextStyle(
                      color: AppColors.deep,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                    deleteIconColor: AppColors.deep,
                    backgroundColor: AppColors.lime,
                    side: const BorderSide(color: AppColors.lime),
                    surfaceTintColor: Colors.transparent,
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _keywordController,
                  onSubmitted: (_) => _addKeyword(),
                  maxLength: 60,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: _darkInputDecoration(
                    'Add another title',
                  ).copyWith(counterText: ''),
                ),
              ),
              const SizedBox(width: 7),
              IconButton.filled(
                onPressed: _addKeyword,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.lime,
                  foregroundColor: AppColors.deep,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                tooltip: 'Add keyword',
                icon: const Icon(Icons.add, size: 18),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${_keywords.length}/12 keywords',
              style: const TextStyle(color: Color(0x66FFFFFF), fontSize: 9),
            ),
          ),
          const SizedBox(height: 20),
          const _FieldLabel('Location'),
          const SizedBox(height: 7),
          TextField(
            controller: _locationController,
            maxLength: 80,
            style: const TextStyle(color: Colors.white, fontSize: 12),
            decoration: _darkInputDecoration('All Malaysia').copyWith(
              counterText: '',
              prefixIcon: const Padding(
                padding: EdgeInsets.only(left: 12, right: 9),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    'MY',
                    style: TextStyle(
                      color: AppColors.lime,
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const _FieldLabel('Result cap'),
          const SizedBox(height: 7),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 100, label: Text('100')),
              ButtonSegment(value: 200, label: Text('200')),
              ButtonSegment(value: 300, label: Text('300')),
            ],
            selected: {_resultCap},
            onSelectionChanged: (selection) {
              setState(() => _resultCap = selection.first);
            },
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              textStyle: const WidgetStatePropertyAll(
                TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
              ),
              foregroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? AppColors.deep
                    : Colors.white70,
              ),
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? AppColors.lime
                    : const Color(0x12FFFFFF),
              ),
              side: const WidgetStatePropertyAll(
                BorderSide(color: Color(0x28FFFFFF)),
              ),
            ),
            showSelectedIcon: false,
          ),
          const SizedBox(height: 7),
          const Text(
            'Results are displayed 100 per page.',
            style: TextStyle(color: Color(0x77FFFFFF), fontSize: 9),
          ),
          const SizedBox(height: 18),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              value: _strictTitle,
              onChanged: (value) => setState(() => _strictTitle = value),
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppColors.lime,
              activeTrackColor: const Color(0x5539A66B),
              title: const Text(
                'Match the job title',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: const Text(
                'Exclude loosely related results.',
                style: TextStyle(color: Color(0x77FFFFFF), fontSize: 9),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0x24000000),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${DateTime.now().day}',
                        style: const TextStyle(
                          color: AppColors.deep,
                          fontSize: 16,
                          height: 1,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        '3 DAYS',
                        style: TextStyle(
                          color: AppColors.deep,
                          fontSize: 6,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 11),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Today through 3 days ago',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Asia/Kuala Lumpur time',
                        style: TextStyle(color: Color(0x77FFFFFF), fontSize: 9),
                      ),
                    ],
                  ),
                ),
                const Text(
                  'LOCKED',
                  style: TextStyle(
                    color: AppColors.lime,
                    fontSize: 7,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _searching ? null : _runSearch,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.coral,
              disabledBackgroundColor: const Color(0x99F26B4F),
              minimumSize: const Size.fromHeight(47),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _searching
                      ? 'Searching public listings…'
                      : 'Find the latest jobs',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Icon(Icons.north_east, color: Colors.white, size: 17),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Uses public pages only. Search at a considerate pace and review JobStreet’s terms.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0x66FFFFFF),
              fontSize: 8,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _darkInputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0x66FFFFFF), fontSize: 11),
      filled: true,
      fillColor: const Color(0x12FFFFFF),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: Color(0x28FFFFFF)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: AppColors.lime),
      ),
    );
  }

  Widget _buildResultsPanel() {
    if (_searching) return _buildLoadingState();
    if (_error.isNotEmpty) return _buildErrorState();
    if (_result == null) return _buildEmptyState();
    return _buildResults();
  }

  Widget _buildEmptyState() {
    return Container(
      color: AppColors.surface,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(45),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 116,
            height: 116,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.mint,
              border: Border.all(color: const Color(0x441F6B65)),
            ),
            child: const Icon(Icons.radar, size: 57, color: AppColors.teal),
          ),
          const SizedBox(height: 28),
          const _Eyebrow('READY WHEN YOU ARE'),
          const SizedBox(height: 11),
          const Text(
            'Your shortlist starts here.',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 36,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.6,
            ),
          ),
          const SizedBox(height: 10),
          const SizedBox(
            width: 470,
            child: Text(
              'Set your keywords, then collect matching developer roles posted within the last 3 days across Malaysia.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 13,
                height: 1.55,
              ),
            ),
          ),
          const SizedBox(height: 28),
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _StepPill(number: '1', label: 'SEARCH'),
              _StepLine(),
              _StepPill(number: '2', label: 'REVIEW'),
              _StepLine(),
              _StepPill(number: '3', label: 'EXPORT'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Container(
      color: AppColors.surface,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(45),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 74,
            height: 74,
            child: CircularProgressIndicator(
              strokeWidth: 5,
              color: AppColors.coral,
              backgroundColor: AppColors.mint,
            ),
          ),
          const SizedBox(height: 28),
          const _Eyebrow('SEARCHING JOBSTREET'),
          const SizedBox(height: 10),
          const Text(
            'Gathering the latest 3 days of roles…',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 34,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.4,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            _progress,
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 6),
          const Text(
            'Checking keywords in small batches, then removing duplicate listings.',
            style: TextStyle(color: AppColors.muted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Container(
      color: AppColors.surface,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(45),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF0EB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFF2C4B9)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.coral,
                shape: BoxShape.circle,
              ),
              child: const Text(
                '!',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Search paused',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _error,
                    style: const TextStyle(
                      color: Color(0xFF76564E),
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _runSearch,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResults() {
    final result = _result!;
    final companyCount = result.jobs.map((job) => job.company).toSet().length;
    final time = TimeOfDay.fromDateTime(result.completedAt).format(context);
    return ColoredBox(
      color: AppColors.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(30, 25, 30, 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Eyebrow('SEARCH COMPLETE · $time'),
                      const SizedBox(height: 7),
                      Text(
                        '${result.jobs.length} recent roles found',
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 31,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_locationController.text.trim().isEmpty ? 'Across Malaysia' : _locationController.text.trim()} · newest first · duplicates removed',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _filteredJobs.isEmpty ? null : _exportCsv,
                  icon: const Icon(Icons.download, size: 15),
                  label: const Text('EXPORT CSV'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ink,
                    side: const BorderSide(color: AppColors.ink),
                    textStyle: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              border: Border.symmetric(
                horizontal: BorderSide(color: AppColors.line),
              ),
            ),
            child: Row(
              children: [
                _Stat(label: 'ROLES', value: '${result.jobs.length}'),
                _Stat(label: 'COMPANIES', value: '$companyCount'),
                _Stat(
                  label: 'FRESHEST',
                  value: result.jobs.isEmpty
                      ? '—'
                      : result.jobs.first.relativeAge(),
                ),
                _Stat(
                  label: 'PAGES CHECKED',
                  value: '${result.successfulRequests}',
                ),
              ],
            ),
          ),
          if (result.warnings.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(30, 16, 30, 0),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4D8),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFEBD89E)),
              ),
              child: const Text(
                'Some keyword pages could not be read, but the available results are shown.',
                style: TextStyle(color: Color(0xFF775D20), fontSize: 10),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(30, 16, 30, 14),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _filterController,
                    onChanged: (_) => setState(() => _page = 1),
                    style: const TextStyle(fontSize: 11),
                    decoration: _lightInputDecoration(
                      'Filter title, company, or location…',
                      Icons.search,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 140,
                  child: DropdownButtonFormField<String>(
                    initialValue: _arrangement,
                    decoration: _lightInputDecoration(null, Icons.work_outline),
                    style: const TextStyle(color: AppColors.ink, fontSize: 10),
                    items: ['All', 'Remote', 'Hybrid', 'On-site']
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        _arrangement = value ?? 'All';
                        _page = 1;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 14),
                Text(
                  '${_filteredJobs.length} shown',
                  style: const TextStyle(color: AppColors.muted, fontSize: 10),
                ),
              ],
            ),
          ),
          const _ResultHeader(),
          Expanded(
            child: _visibleJobs.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'No roles match these filters.',
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _filterController.clear();
                              _arrangement = 'All';
                            });
                          },
                          child: const Text('Clear filters'),
                        ),
                      ],
                    ),
                  )
                : Scrollbar(
                    thumbVisibility: true,
                    child: ListView.separated(
                      itemCount: _visibleJobs.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: AppColors.line),
                      itemBuilder: (context, index) {
                        final job = _visibleJobs[index];
                        return _JobRow(
                          number: (_page - 1) * _pageSize + index + 1,
                          job: job,
                          onOpen: () => _openJob(job),
                        );
                      },
                    ),
                  ),
          ),
          if (_pageCount > 1)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.line)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton(
                    onPressed: _page == 1
                        ? null
                        : () => setState(() => _page -= 1),
                    child: const Text('← Previous'),
                  ),
                  Text(
                    'Page $_page of $_pageCount · 100 per page',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 10,
                    ),
                  ),
                  OutlinedButton(
                    onPressed: _page == _pageCount
                        ? null
                        : () => setState(() => _page += 1),
                    child: const Text('Next →'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  InputDecoration _lightInputDecoration(String? hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.muted, fontSize: 10),
      prefixIcon: Icon(icon, size: 16, color: AppColors.teal),
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.teal),
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.coral,
        fontSize: 9,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.4,
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({required this.number, required this.label});
  final String number;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.line),
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: AppColors.teal,
              fontSize: 9,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 8,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }
}

class _StepLine extends StatelessWidget {
  const _StepLine();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 27,
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: AppColors.line,
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        decoration: const BoxDecoration(
          border: Border(right: BorderSide(color: AppColors.line)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 7,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultHeader extends StatelessWidget {
  const _ResultHeader();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      color: AppColors.muted,
      fontSize: 7,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.9,
    );
    return Container(
      height: 33,
      padding: const EdgeInsets.only(left: 51, right: 25),
      decoration: const BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: AppColors.line)),
      ),
      child: const Row(
        children: [
          Expanded(flex: 5, child: Text('ROLE & COMPANY', style: style)),
          Expanded(flex: 2, child: Text('LOCATION', style: style)),
          SizedBox(width: 100, child: Text('POSTED', style: style)),
          SizedBox(width: 36),
        ],
      ),
    );
  }
}

class _JobRow extends StatelessWidget {
  const _JobRow({
    required this.number,
    required this.job,
    required this.onOpen,
  });
  final int number;
  final JobListing job;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 96),
      padding: const EdgeInsets.fromLTRB(18, 15, 25, 15),
      child: Row(
        children: [
          SizedBox(
            width: 33,
            child: Align(
              alignment: Alignment.topLeft,
              child: Text(
                number.toString().padLeft(2, '0'),
                style: const TextStyle(color: Color(0xFF9AA7A3), fontSize: 8),
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  children: [
                    ...job.matchedKeywords
                        .take(2)
                        .map((keyword) => _Tag(text: keyword)),
                    if (job.arrangement.isNotEmpty)
                      _Tag(text: job.arrangement, muted: true),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  job.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.25,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  job.company.isEmpty ? 'Company not listed' : job.company,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.teal,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${job.salary.isEmpty ? 'Salary not listed' : job.salary} · '
                  '${job.workType.isEmpty ? 'Work type not listed' : job.workType}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted, fontSize: 8),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 2,
            child: Text(
              job.location,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 9,
                height: 1.35,
              ),
            ),
          ),
          SizedBox(
            width: 100,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  job.relativeAge(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  job.malaysiaDateTimeDisplay,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 7,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 36,
            height: 36,
            child: IconButton.outlined(
              onPressed: onOpen,
              tooltip: 'Open on JobStreet',
              icon: const Icon(Icons.north_east, size: 15),
              style: IconButton.styleFrom(
                foregroundColor: AppColors.ink,
                side: const BorderSide(color: AppColors.line),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, this.muted = false});
  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: muted ? const Color(0xFFECEEEA) : AppColors.mint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: muted ? const Color(0xFF6F7B78) : AppColors.teal,
          fontSize: 6,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
