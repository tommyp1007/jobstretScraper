import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'jobstreet_scraper.dart';
import 'malaysia_coverage.dart';

void main() {
  runApp(const JobScoutApp());
}

const defaultJobKeywords = [
  'Solutions Developer',
  'Developer',
  'Mobile',
  'Mobile Developer',
  'Software',
  'Software Engineer',
  'Android',
  'Flutter',
  'Swift Developer',
  'Full Stack',
  'Full-Stack',
  'Fullstack',
  'Front-End',
  'Frontend',
  'Multimedia',
  'Backend',
  'Back-End',
  'Technical',
  'Technician',
  'Software Tester',
  'Tester',
];

List<String> prioritizedMatchedKeywords(
  Iterable<String> values, {
  int limit = 3,
}) {
  final defaults = defaultJobKeywords
      .map((value) => value.toLowerCase())
      .toSet();
  final keywords = values.toList();
  keywords.sort((a, b) {
    final aIsDefault = defaults.contains(a.toLowerCase());
    final bIsDefault = defaults.contains(b.toLowerCase());
    if (aIsDefault == bIsDefault) return 0;
    return aIsDefault ? 1 : -1;
  });
  return keywords.take(limit).toList();
}

enum JobSortField { postedTime, title }

enum JobSortDirection { ascending, descending }

enum AppAppearanceMode { system, light, dark }

class _ResultFilterSelection {
  const _ResultFilterSelection({
    required this.arrangement,
    required this.sortField,
    required this.sortDirection,
  });

  final String arrangement;
  final JobSortField sortField;
  final JobSortDirection sortDirection;
}

List<JobListing> sortJobListings(
  Iterable<JobListing> jobs, {
  required JobSortField field,
  required JobSortDirection direction,
}) {
  final sorted = jobs.toList();
  sorted.sort((a, b) {
    var comparison = switch (field) {
      JobSortField.postedTime => a.listingDate.compareTo(b.listingDate),
      JobSortField.title => a.title.toLowerCase().compareTo(
        b.title.toLowerCase(),
      ),
    };
    if (comparison == 0) {
      comparison = a.id.compareTo(b.id);
    }
    return direction == JobSortDirection.ascending ? comparison : -comparison;
  });
  return sorted;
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

class JobScoutApp extends StatefulWidget {
  const JobScoutApp({super.key, this.scraper});

  final JobstreetScraper? scraper;

  @override
  State<JobScoutApp> createState() => _JobScoutAppState();
}

class _JobScoutAppState extends State<JobScoutApp> {
  static const _appearanceModeKey = 'jobscout_appearance_mode';
  static const _darkModeKey = 'jobscout_dark_mode';
  AppAppearanceMode _appearanceMode = AppAppearanceMode.system;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreTheme());
  }

  Future<void> _restoreTheme() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final savedAppearance = preferences.getString(_appearanceModeKey);
      final parsedAppearance = AppAppearanceMode.values
          .where((mode) => mode.name == savedAppearance)
          .firstOrNull;
      if (mounted && parsedAppearance != null) {
        setState(() => _appearanceMode = parsedAppearance);
        return;
      }
      final savedMode = preferences.getBool(_darkModeKey);
      if (mounted && savedMode != null) {
        setState(
          () => _appearanceMode = savedMode
              ? AppAppearanceMode.dark
              : AppAppearanceMode.light,
        );
      }
    } catch (_) {
      // Follow the device appearance if local preferences are unavailable.
    }
  }

  Future<void> _setAppearanceMode(AppAppearanceMode value) async {
    setState(() => _appearanceMode = value);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_appearanceModeKey, value.name);
      await preferences.remove(_darkModeKey);
    } catch (_) {
      // The visual change still applies for the current session.
    }
  }

  ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.teal,
          brightness: brightness,
        ).copyWith(
          primary: dark ? AppColors.lime : AppColors.deep,
          onPrimary: dark ? AppColors.deep : Colors.white,
          secondary: AppColors.coral,
          onSecondary: Colors.white,
          surface: dark ? const Color(0xFF111C1B) : AppColors.surface,
          onSurface: dark ? const Color(0xFFF1F4EE) : AppColors.ink,
          onSurfaceVariant: dark ? const Color(0xFFAAB8B4) : AppColors.muted,
          surfaceContainerLowest: dark
              ? const Color(0xFF0C1514)
              : const Color(0xFFFFFFFF),
          surfaceContainerLow: dark
              ? const Color(0xFF162523)
              : const Color(0xFFFFFFFF),
          surfaceContainerHighest: dark
              ? const Color(0xFF233835)
              : AppColors.mint,
          outline: dark ? const Color(0xFF687873) : AppColors.line,
          outlineVariant: dark ? const Color(0xFF354743) : AppColors.line,
          tertiary: dark ? const Color(0xFF7FD2C7) : AppColors.teal,
          errorContainer: dark
              ? const Color(0xFF4B2823)
              : const Color(0xFFFFF0EB),
          onErrorContainer: dark
              ? const Color(0xFFFFDAD2)
              : const Color(0xFF76564E),
        );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'Segoe UI',
      scaffoldBackgroundColor: dark ? const Color(0xFF081311) : AppColors.paper,
      colorScheme: scheme,
      dividerColor: scheme.outlineVariant,
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.coral,
        selectionColor: Color(0x55F26B4F),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JobScout MY',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: switch (_appearanceMode) {
        AppAppearanceMode.system => ThemeMode.system,
        AppAppearanceMode.light => ThemeMode.light,
        AppAppearanceMode.dark => ThemeMode.dark,
      },
      home: JobScoutHome(
        scraper: widget.scraper,
        appearanceMode: _appearanceMode,
        onAppearanceModeChanged: _setAppearanceMode,
      ),
    );
  }
}

class JobScoutHome extends StatefulWidget {
  const JobScoutHome({
    super.key,
    this.scraper,
    required this.appearanceMode,
    required this.onAppearanceModeChanged,
  });

  final JobstreetScraper? scraper;
  final AppAppearanceMode appearanceMode;
  final ValueChanged<AppAppearanceMode> onAppearanceModeChanged;

  @override
  State<JobScoutHome> createState() => _JobScoutHomeState();
}

class _JobScoutHomeState extends State<JobScoutHome>
    with SingleTickerProviderStateMixin {
  static const _pageSize = 100;
  static const _keywordsKey = 'jobscout_keywords';
  static const _coverageKey = 'jobscout_coverage';

  final _keywordController = TextEditingController();
  final _filterController = TextEditingController();
  final _searchPanelScrollController = ScrollController();
  final _resultsScrollController = ScrollController();
  late final JobstreetScraper _scraper;
  late final TabController _mobileTabController;

  List<String> _keywords = [...defaultJobKeywords];
  Set<String> _selectedCoverageIds = {wholeMalaysiaCoverageId};
  SearchResult? _result;
  bool _includeRelatedRoles = true;
  int _resultCap = 100;
  bool _searching = false;
  String _error = '';
  String _progress = '';
  String _arrangement = 'All';
  JobSortField _sortField = JobSortField.postedTime;
  JobSortDirection _sortDirection = JobSortDirection.descending;
  int _page = 1;
  Timer? _ageTicker;

  @override
  void initState() {
    super.initState();
    _scraper = widget.scraper ?? JobstreetScraper();
    _mobileTabController = TabController(length: 2, vsync: this);
    unawaited(_restoreKeywords());
    unawaited(_restoreCoverage());
    _ageTicker = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && _result != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _ageTicker?.cancel();
    _keywordController.dispose();
    _filterController.dispose();
    _searchPanelScrollController.dispose();
    _resultsScrollController.dispose();
    _mobileTabController.dispose();
    super.dispose();
  }

  List<JobListing> get _filteredJobs {
    final needle = _filterController.text.trim().toLowerCase();
    final filtered = (_result?.jobs ?? []).where((job) {
      final matchesText =
          needle.isEmpty ||
          [
            job.title,
            job.company,
            job.location,
            job.salary,
            job.classification,
            job.teaser,
            job.matchedKeywords.join(' '),
          ].join(' ').toLowerCase().contains(needle);
      final matchesArrangement =
          _arrangement == 'All' ||
          job.arrangement.toLowerCase().contains(_arrangement.toLowerCase());
      return matchesText && matchesArrangement;
    }).toList();
    return sortJobListings(
      filtered,
      field: _sortField,
      direction: _sortDirection,
    );
  }

  String get _sortDescription => switch ((_sortField, _sortDirection)) {
    (JobSortField.postedTime, JobSortDirection.descending) =>
      'posted time · newest first',
    (JobSortField.postedTime, JobSortDirection.ascending) =>
      'posted time · oldest first',
    (JobSortField.title, JobSortDirection.ascending) => 'job title · A–Z',
    (JobSortField.title, JobSortDirection.descending) => 'job title · Z–A',
  };

  int get _pageCount =>
      (_filteredJobs.length / _pageSize).ceil().clamp(1, 999).toInt();

  List<JobListing> get _visibleJobs {
    final start = (_page - 1) * _pageSize;
    if (start >= _filteredJobs.length) return const [];
    return _filteredJobs.skip(start).take(_pageSize).toList();
  }

  List<MalaysiaCoverageOption> get _selectedCoverage =>
      selectedCoverageOptions(_selectedCoverageIds);

  List<String> get _coverageQueries =>
      selectedCoverageQueries(_selectedCoverageIds);

  List<String> get _coverageExclusions =>
      excludedCoverageQueries(_selectedCoverageIds);

  String get _coverageSummary {
    final selected = _selectedCoverage;
    if (selected.any(
      (option) => option.type == MalaysiaCoverageType.nationwide,
    )) {
      return 'Whole Malaysia';
    }
    if (selected.length == 1) {
      final option = selected.first;
      return option.state == null || option.state == option.label
          ? option.label
          : '${option.label}, ${option.state}';
    }
    return '${selected.length} selected areas';
  }

  String _coverageChipLabel(MalaysiaCoverageOption option) {
    final baseLabel = option.state == null || option.state == option.label
        ? option.label
        : '${option.label}, ${option.state}';
    if (!isCoverageParent(option)) return baseLabel;
    final descendants = coverageDescendants(option.id);
    final selectedCount = selectedDescendantCount(
      _selectedCoverageIds,
      option.id,
    );
    if (selectedCount == descendants.length) return baseLabel;
    return '$baseLabel ($selectedCount/${descendants.length})';
  }

  Future<void> _restoreKeywords() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final savedKeywords = preferences.getStringList(_keywordsKey);
      if (!mounted || savedKeywords == null) return;
      final cleanedKeywords = _normaliseKeywords(savedKeywords);
      if (cleanedKeywords.isNotEmpty) {
        setState(() => _keywords = cleanedKeywords);
      }
    } catch (_) {
      // Default keywords remain available if local preferences cannot be read.
    }
  }

  Future<void> _restoreCoverage() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final savedCoverage = preferences.getStringList(_coverageKey);
      if (!mounted || savedCoverage == null) return;
      final validIds = normaliseCoverageSelection(
        savedCoverage,
        expandUnexpandedParents: true,
      );
      if (validIds.isNotEmpty) {
        setState(() => _selectedCoverageIds = validIds);
      }
    } catch (_) {
      // Whole Malaysia remains selected if preferences cannot be read.
    }
  }

  List<String> _normaliseKeywords(Iterable<String> keywords) {
    final unique = <String, String>{};
    for (final keyword in keywords) {
      final value = keyword.trim();
      if (value.isEmpty) continue;
      unique.putIfAbsent(value.toLowerCase(), () => value);
    }
    return unique.values.take(JobstreetScraper.maxKeywords).toList();
  }

  Future<void> _saveKeywords() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setStringList(_keywordsKey, List.of(_keywords));
    } catch (_) {
      _showMessage('Keywords are saved for this session only on this device.');
    }
  }

  Future<void> _saveCoverage() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setStringList(
        _coverageKey,
        _selectedCoverageIds.toList(),
      );
    } catch (_) {
      _showMessage('Coverage is saved for this session only on this device.');
    }
  }

  void _removeKeyword(String keyword) {
    setState(() => _keywords.remove(keyword));
    unawaited(_saveKeywords());
  }

  void _resetKeywords() {
    setState(() => _keywords = [...defaultJobKeywords]);
    unawaited(_saveKeywords());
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
    if (_keywords.length >= JobstreetScraper.maxKeywords) {
      _showMessage('A maximum of 30 keywords is supported.');
      return;
    }
    setState(() {
      _keywords.add(value);
      _keywordController.clear();
    });
    unawaited(_saveKeywords());
  }

  void _removeCoverage(String id) {
    setState(() {
      _selectedCoverageIds.remove(id);
      for (final descendant in coverageDescendants(id)) {
        _selectedCoverageIds.remove(descendant.id);
      }
      final parentId = coverageParentIdByChildId[id];
      if (parentId != null &&
          selectedDescendantCount(_selectedCoverageIds, parentId) == 0) {
        _selectedCoverageIds.remove(parentId);
      }
      _selectedCoverageIds = normaliseCoverageSelection(_selectedCoverageIds);
    });
    unawaited(_saveCoverage());
  }

  Future<void> _chooseCoverage() async {
    final searchController = TextEditingController();
    final draft = Set<String>.of(_selectedCoverageIds);
    MalaysiaCoverageType? typeFilter;
    var limitReached = false;

    final selection = await showDialog<Set<String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setModalState) {
          final needle = searchController.text.trim().toLowerCase();
          final visibleOptions = malaysiaCoverageOptions.where((option) {
            final matchesType = typeFilter == null || option.type == typeFilter;
            final matchesText =
                needle.isEmpty || option.searchText.contains(needle);
            return matchesType && matchesText;
          }).toList();
          return Dialog(
            insetPadding: const EdgeInsets.all(16),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680, maxHeight: 720),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Choose Malaysia coverage',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Choose up to 8 coverage groups. Selecting a state includes all of its cities, towns, and districts.',
                                style: TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          tooltip: 'Close coverage list',
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: TextField(
                      controller: searchController,
                      autofocus: true,
                      onChanged: (_) => setModalState(() {}),
                      decoration: const InputDecoration(
                        hintText:
                            'Search state, territory, city, town, or district',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        _CoverageFilterChip(
                          label: 'All',
                          selected: typeFilter == null,
                          onSelected: () =>
                              setModalState(() => typeFilter = null),
                        ),
                        ...MalaysiaCoverageType.values
                            .where(
                              (type) => type != MalaysiaCoverageType.nationwide,
                            )
                            .map(
                              (type) => Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: _CoverageFilterChip(
                                  label: switch (type) {
                                    MalaysiaCoverageType.state => 'States',
                                    MalaysiaCoverageType.federalTerritory =>
                                      'Federal territories',
                                    MalaysiaCoverageType.city =>
                                      'Cities & towns',
                                    MalaysiaCoverageType.district =>
                                      'Districts',
                                    MalaysiaCoverageType.nationwide =>
                                      'Whole Malaysia',
                                  },
                                  selected: typeFilter == type,
                                  onSelected: () =>
                                      setModalState(() => typeFilter = type),
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                  if (limitReached)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 9, 20, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'You can select up to 8 coverage groups. A state and all of its child areas count as one group.',
                          style: TextStyle(
                            color: AppColors.coral,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: visibleOptions.isEmpty
                        ? const Center(child: Text('No matching areas found.'))
                        : ListView.builder(
                            itemCount: visibleOptions.length,
                            itemBuilder: (context, index) {
                              final option = visibleOptions[index];
                              final descendants = coverageDescendants(
                                option.id,
                              );
                              final optionIsParent = isCoverageParent(option);
                              final selectedChildren = optionIsParent
                                  ? descendants
                                        .where(
                                          (child) => draft.contains(child.id),
                                        )
                                        .length
                                  : 0;
                              final selected = draft.contains(option.id);
                              final bool? checkboxValue = optionIsParent
                                  ? selectedChildren == descendants.length &&
                                            descendants.isNotEmpty
                                        ? true
                                        : selectedChildren > 0
                                        ? null
                                        : false
                                  : selected;
                              final subtitle =
                                  option.type == MalaysiaCoverageType.nationwide
                                  ? 'Every Malaysian location'
                                  : optionIsParent
                                  ? '${option.typeLabel} · $selectedChildren/${descendants.length} child areas selected'
                                  : '${option.typeLabel} · ${option.state}';
                              return CheckboxListTile(
                                value: checkboxValue,
                                tristate: optionIsParent,
                                dense: true,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                secondary: Icon(switch (option.type) {
                                  MalaysiaCoverageType.nationwide =>
                                    Icons.public,
                                  MalaysiaCoverageType.state =>
                                    Icons.map_outlined,
                                  MalaysiaCoverageType.federalTerritory =>
                                    Icons.account_balance_outlined,
                                  MalaysiaCoverageType.city =>
                                    Icons.location_city_outlined,
                                  MalaysiaCoverageType.district =>
                                    Icons.grid_view_outlined,
                                }, size: 19),
                                title: Text(
                                  option.label,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  subtitle,
                                  style: const TextStyle(fontSize: 10),
                                ),
                                onChanged: (_) {
                                  setModalState(() {
                                    limitReached = false;
                                    if (option.type ==
                                        MalaysiaCoverageType.nationwide) {
                                      draft
                                        ..clear()
                                        ..add(wholeMalaysiaCoverageId);
                                      return;
                                    }
                                    draft.remove(wholeMalaysiaCoverageId);
                                    if (optionIsParent) {
                                      if (checkboxValue == true) {
                                        draft.remove(option.id);
                                        draft.removeAll(
                                          descendants.map((child) => child.id),
                                        );
                                        if (draft.isEmpty) {
                                          draft.add(wholeMalaysiaCoverageId);
                                        }
                                        return;
                                      }
                                      final expanded = Set<String>.of(draft)
                                        ..add(option.id)
                                        ..addAll(
                                          descendants.map((child) => child.id),
                                        );
                                      if (coverageSelectionScopeCount(
                                            expanded,
                                          ) >
                                          maxCoverageSelections) {
                                        limitReached = true;
                                        return;
                                      }
                                      draft
                                        ..clear()
                                        ..addAll(expanded);
                                      return;
                                    }
                                    if (selected) {
                                      draft.remove(option.id);
                                      final parentId =
                                          coverageParentIdByChildId[option.id];
                                      if (parentId != null &&
                                          selectedDescendantCount(
                                                draft,
                                                parentId,
                                              ) ==
                                              0) {
                                        draft.remove(parentId);
                                      }
                                      if (draft.isEmpty) {
                                        draft.add(wholeMalaysiaCoverageId);
                                      }
                                      return;
                                    }
                                    final expanded = Set<String>.of(draft)
                                      ..add(option.id);
                                    if (coverageSelectionScopeCount(expanded) >
                                        maxCoverageSelections) {
                                      limitReached = true;
                                      return;
                                    }
                                    draft.add(option.id);
                                  });
                                },
                              );
                            },
                          ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            draft.contains(wholeMalaysiaCoverageId)
                                ? 'Whole Malaysia selected'
                                : '${coverageSelectionScopeCount(draft)}/$maxCoverageSelections coverage groups selected',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 6),
                        FilledButton.icon(
                          onPressed: () => Navigator.pop(
                            dialogContext,
                            normaliseCoverageSelection(draft),
                          ),
                          icon: const Icon(Icons.check, size: 17),
                          label: const Text('Apply'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    // Keep the controller alive through the dialog's exit animation.
    unawaited(
      Future<void>.delayed(
        const Duration(milliseconds: 400),
        searchController.dispose,
      ),
    );
    if (!mounted || selection == null) return;
    setState(() => _selectedCoverageIds = selection);
    unawaited(_saveCoverage());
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

    if (MediaQuery.sizeOf(context).width < 760) {
      _mobileTabController.animateTo(1);
    }

    try {
      final result = await _scraper.search(
        SearchRequest(
          keywords: List.of(_keywords),
          locations: _coverageQueries,
          excludedLocations: _coverageExclusions,
          strictTitle: !_includeRelatedRoles,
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
      final opened = await launchUrl(
        Uri.parse(job.url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) throw const FormatException();
    } catch (_) {
      _showMessage('The job link could not be opened on this device.');
    }
  }

  Future<void> _exportCsv({BuildContext? shareContext}) async {
    final jobs = _filteredJobs;
    if (jobs.isEmpty) return;
    final date = DateTime.now().toIso8601String().substring(0, 10);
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
        'Relevance',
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
          job.relevanceLabel,
          job.url,
        ],
      ),
    ];
    final csv = rows.map((row) => row.map(_csvCell).join(',')).join('\r\n');
    final fileName = 'jobstreet-developer-jobs-$date.csv';

    try {
      if (Platform.isWindows) {
        final profile = Platform.environment['USERPROFILE'];
        if (profile == null || profile.isEmpty) {
          _showMessage('The Windows Downloads folder could not be found.');
          return;
        }

        final downloads = Directory(
          '$profile${Platform.pathSeparator}Downloads',
        );
        await downloads.create(recursive: true);
        var file = File('${downloads.path}${Platform.pathSeparator}$fileName');
        if (await file.exists()) {
          final time = DateTime.now().millisecondsSinceEpoch;
          file = File(
            '${downloads.path}${Platform.pathSeparator}'
            'jobstreet-developer-jobs-$date-$time.csv',
          );
        }
        await file.writeAsString('\uFEFF$csv', flush: true);
        await Process.run('explorer.exe', ['/select,${file.path}']);
        _showMessage('CSV saved to your Downloads folder.');
        return;
      }

      final renderBox = shareContext?.findRenderObject() as RenderBox?;
      final origin = renderBox == null
          ? null
          : renderBox.localToGlobal(Offset.zero) & renderBox.size;
      await SharePlus.instance.share(
        ShareParams(
          title: 'JobScout MY results',
          subject: 'JobScout MY results',
          text: 'JobStreet Malaysia jobs exported by JobScout MY.',
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode('\uFEFF$csv')),
              mimeType: 'text/csv',
            ),
          ],
          fileNameOverrides: [fileName],
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      _showMessage('The CSV could not be exported on this device.');
    }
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
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      bottomNavigationBar: const _CopyrightBar(),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, outerConstraints) {
            final isMobile = outerConstraints.maxWidth < 760;
            final compactHeader = outerConstraints.maxWidth < 1050;
            return Column(
              children: [
                _buildHeader(compact: compactHeader),
                if (isMobile)
                  Material(
                    color: colors.surface,
                    child: TabBar(
                      controller: _mobileTabController,
                      labelColor: colors.onSurface,
                      unselectedLabelColor: colors.onSurfaceVariant,
                      indicatorColor: AppColors.coral,
                      indicatorWeight: 3,
                      tabs: const [
                        Tab(icon: Icon(Icons.tune, size: 18), text: 'Search'),
                        Tab(
                          icon: Icon(Icons.work_outline, size: 18),
                          text: 'Results',
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: isMobile
                      ? TabBarView(
                          controller: _mobileTabController,
                          children: [_buildSearchPanel(), _buildResultsPanel()],
                        )
                      : LayoutBuilder(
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
                                  padding: const EdgeInsets.fromLTRB(
                                    22,
                                    16,
                                    22,
                                    22,
                                  ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: colors.surface,
                                      borderRadius: BorderRadius.circular(22),
                                      border: Border.all(
                                        color: colors.outlineVariant,
                                      ),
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
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader({required bool compact}) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      height: compact ? 62 : 74,
      padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 28),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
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
          Text(
            'JobScout ',
            style: TextStyle(
              color: colors.onSurface,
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
          PopupMenuButton<AppAppearanceMode>(
            onSelected: widget.onAppearanceModeChanged,
            tooltip:
                'Appearance: ${switch (widget.appearanceMode) {
                  AppAppearanceMode.system => 'System',
                  AppAppearanceMode.light => 'Light',
                  AppAppearanceMode.dark => 'Dark',
                }}',
            icon: Icon(switch (widget.appearanceMode) {
              AppAppearanceMode.system => Icons.brightness_auto_outlined,
              AppAppearanceMode.light => Icons.light_mode_outlined,
              AppAppearanceMode.dark => Icons.dark_mode_outlined,
            }, size: 20),
            iconColor: colors.onSurface,
            itemBuilder: (context) => AppAppearanceMode.values
                .map(
                  (mode) => PopupMenuItem(
                    value: mode,
                    child: Row(
                      children: [
                        Icon(switch (mode) {
                          AppAppearanceMode.system =>
                            Icons.brightness_auto_outlined,
                          AppAppearanceMode.light => Icons.light_mode_outlined,
                          AppAppearanceMode.dark => Icons.dark_mode_outlined,
                        }, size: 19),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Text(switch (mode) {
                            AppAppearanceMode.system => 'Use device setting',
                            AppAppearanceMode.light => 'Light mode',
                            AppAppearanceMode.dark => 'Dark mode',
                          }),
                        ),
                        if (widget.appearanceMode == mode)
                          const Icon(Icons.check, size: 18),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(width: 6),
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Color(0xFF50A56A),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 9),
          if (!compact)
            Text(
              'PUBLIC LISTINGS · MALAYSIA · ANDROID · IOS · WINDOWS',
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
          if (compact) Icon(Icons.smartphone, color: colors.tertiary, size: 20),
        ],
      ),
    );
  }

  Widget _buildSearchPanel() {
    return ColoredBox(
      color: AppColors.deep,
      child: Scrollbar(
        controller: _searchPanelScrollController,
        thumbVisibility: true,
        trackVisibility: true,
        interactive: true,
        thickness: 10,
        radius: const Radius.circular(10),
        child: ListView(
          controller: _searchPanelScrollController,
          primary: false,
          padding: const EdgeInsets.fromLTRB(26, 26, 18, 26),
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
                  onPressed: _resetKeywords,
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
              'Added terms stay saved on this device until you remove them.',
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
                      onDeleted: () => _removeKeyword(keyword),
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
                '${_keywords.length}/30 keywords',
                style: const TextStyle(color: Color(0x66FFFFFF), fontSize: 9),
              ),
            ),
            const SizedBox(height: 20),
            const _FieldLabel('Malaysia coverage'),
            const SizedBox(height: 5),
            const Text(
              'Selecting a state automatically includes all of its cities, towns, and districts.',
              style: TextStyle(color: Color(0x88FFFFFF), fontSize: 10),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 7,
              children: _selectedCoverage
                  .map(
                    (option) => InputChip(
                      label: Text(_coverageChipLabel(option)),
                      onPressed: _chooseCoverage,
                      onDeleted: option.type == MalaysiaCoverageType.nationwide
                          ? null
                          : () => _removeCoverage(option.id),
                      deleteIcon: const Icon(Icons.close, size: 13),
                      labelStyle: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                      deleteIconColor: Colors.white,
                      color: const WidgetStatePropertyAll(Color(0xFF1F625B)),
                      backgroundColor: const Color(0xFF1F625B),
                      side: const BorderSide(color: Color(0xFF77AAA4)),
                      surfaceTintColor: Colors.transparent,
                      shape: const StadiumBorder(),
                      visualDensity: VisualDensity.compact,
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 7),
            OutlinedButton.icon(
              onPressed: _chooseCoverage,
              icon: const Icon(Icons.add_location_alt_outlined, size: 18),
              label: Row(
                children: [
                  Expanded(
                    child: Text(
                      _coverageSummary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.left,
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down, size: 18),
                ],
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(44),
                alignment: Alignment.centerLeft,
                side: const BorderSide(color: Color(0x48FFFFFF)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Catalogue: 13 states · 3 federal territories · 397 cities & towns · 156 districts. Whole Malaysia includes everything.',
              style: TextStyle(
                color: Color(0x88FFFFFF),
                fontSize: 9,
                height: 1.35,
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
                value: _includeRelatedRoles,
                onChanged: (value) =>
                    setState(() => _includeRelatedRoles = value),
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.lime,
                activeTrackColor: const Color(0x5539A66B),
                title: const Text(
                  'Include related roles',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: const Text(
                  'Match titles, job details, and related role terms.',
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
                          '7 DAYS',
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
                          'Today through 7 days ago',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Asia/Kuala Lumpur time',
                          style: TextStyle(
                            color: Color(0x77FFFFFF),
                            fontSize: 9,
                          ),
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
                  Expanded(
                    child: Text(
                      _searching
                          ? 'Searching public listings…'
                          : 'Find the latest jobs',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final colors = Theme.of(context).colorScheme;
        final compact = constraints.maxWidth < 700;
        return Container(
          color: colors.surface,
          alignment: Alignment.center,
          padding: EdgeInsets.all(compact ? 20 : 45),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: compact ? 96 : 116,
                  height: compact ? 96 : 116,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.surfaceContainerHighest,
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Icon(
                    Icons.radar,
                    size: compact ? 47 : 57,
                    color: colors.tertiary,
                  ),
                ),
                SizedBox(height: compact ? 20 : 28),
                const _Eyebrow('READY WHEN YOU ARE'),
                const SizedBox(height: 11),
                Text(
                  'Your shortlist starts here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: compact ? 27 : 36,
                    fontWeight: FontWeight.w800,
                    letterSpacing: compact ? -0.8 : -1.6,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: 470,
                  child: Text(
                    'Set your keywords, then collect matching developer roles posted within the last 7 days across Malaysia.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 13,
                      height: 1.55,
                    ),
                  ),
                ),
                SizedBox(height: compact ? 20 : 28),
                if (compact)
                  const Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _StepPill(number: '1', label: 'SEARCH'),
                      _StepPill(number: '2', label: 'REVIEW'),
                      _StepPill(number: '3', label: 'EXPORT'),
                    ],
                  )
                else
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
          ),
        );
      },
    );
  }

  Widget _buildLoadingState() {
    final colors = Theme.of(context).colorScheme;
    return Container(
      color: colors.surface,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(45),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 74,
            height: 74,
            child: CircularProgressIndicator(
              strokeWidth: 5,
              color: AppColors.coral,
              backgroundColor: colors.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 28),
          const _Eyebrow('SEARCHING JOBSTREET'),
          const SizedBox(height: 10),
          Text(
            'Gathering the latest 7 days of roles…',
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 34,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.4,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            _progress,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            'Checking keywords in small batches, then removing duplicate listings.',
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    final colors = Theme.of(context).colorScheme;
    return Container(
      color: colors.surface,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(45),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.error.withValues(alpha: 0.35)),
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
                  Text(
                    'Search paused',
                    style: TextStyle(
                      color: colors.onErrorContainer,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _error,
                    style: TextStyle(
                      color: colors.onErrorContainer,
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

  Future<void> _showResultFilters() async {
    var arrangement = _arrangement;
    var sortField = _sortField;
    var sortDirection = _sortDirection;
    final selection = await showModalBottomSheet<_ResultFilterSelection>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final colors = Theme.of(context).colorScheme;
          final decoration = InputDecoration(
            filled: true,
            fillColor: colors.surfaceContainerLow,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          );
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              2,
              20,
              20 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Filter & sort',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 18),
                DropdownButtonFormField<String>(
                  key: ValueKey('sheet-arrangement-$arrangement'),
                  initialValue: arrangement,
                  decoration: decoration.copyWith(
                    labelText: 'Work arrangement',
                    prefixIcon: const Icon(Icons.work_outline),
                  ),
                  items: ['All', 'Remote', 'Hybrid', 'On-site']
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setSheetState(() => arrangement = value ?? 'All'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<JobSortField>(
                  key: ValueKey('sheet-sort-field-$sortField'),
                  initialValue: sortField,
                  decoration: decoration.copyWith(
                    labelText: 'Sort by',
                    prefixIcon: const Icon(Icons.sort),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: JobSortField.postedTime,
                      child: Text('Posted time'),
                    ),
                    DropdownMenuItem(
                      value: JobSortField.title,
                      child: Text('Job title'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setSheetState(() => sortField = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<JobSortDirection>(
                  key: ValueKey('sheet-sort-direction-$sortDirection'),
                  initialValue: sortDirection,
                  decoration: decoration.copyWith(
                    labelText: 'Order',
                    prefixIcon: Icon(
                      sortDirection == JobSortDirection.ascending
                          ? Icons.arrow_upward
                          : Icons.arrow_downward,
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: JobSortDirection.ascending,
                      child: Text('Ascending'),
                    ),
                    DropdownMenuItem(
                      value: JobSortDirection.descending,
                      child: Text('Descending'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setSheetState(() => sortDirection = value);
                    }
                  },
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(
                        sheetContext,
                        const _ResultFilterSelection(
                          arrangement: 'All',
                          sortField: JobSortField.postedTime,
                          sortDirection: JobSortDirection.descending,
                        ),
                      ),
                      child: const Text('Reset'),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: () => Navigator.pop(
                        sheetContext,
                        _ResultFilterSelection(
                          arrangement: arrangement,
                          sortField: sortField,
                          sortDirection: sortDirection,
                        ),
                      ),
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Apply filters'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    if (!mounted || selection == null) return;
    setState(() {
      _arrangement = selection.arrangement;
      _sortField = selection.sortField;
      _sortDirection = selection.sortDirection;
      _page = 1;
    });
  }

  Widget _buildResults() {
    final result = _result!;
    final companyCount = result.jobs.map((job) => job.company).toSet().length;
    final freshestJob = result.jobs.isEmpty
        ? null
        : result.jobs.reduce(
            (current, candidate) =>
                candidate.listingDate.isAfter(current.listingDate)
                ? candidate
                : current,
          );
    final time = TimeOfDay.fromDateTime(result.completedAt).format(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final colors = Theme.of(context).colorScheme;
        final compact = constraints.maxWidth < 700;
        final inlineFilters = constraints.maxWidth >= 1000;
        final horizontalPadding = compact ? 14.0 : 22.0;
        final location = _coverageSummary;
        final details = compact
            ? '$companyCount companies · ${result.successfulRequests} pages checked'
            : '$companyCount companies · freshest ${freshestJob?.relativeAge() ?? '—'} · '
                  '${result.successfulRequests} pages checked';

        final summary = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _Eyebrow('SEARCH COMPLETE · $time'),
            const SizedBox(height: 4),
            Text(
              '${result.jobs.length} recent roles found',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: compact ? 21 : 27,
                fontWeight: FontWeight.w800,
                letterSpacing: compact ? -0.6 : -1.1,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$location · latest 7 days · $details',
              maxLines: compact ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 9.5),
            ),
          ],
        );
        final exportButton = Builder(
          builder: (shareContext) => compact
              ? IconButton.outlined(
                  onPressed: _filteredJobs.isEmpty
                      ? null
                      : () => _exportCsv(shareContext: shareContext),
                  tooltip: 'Export CSV',
                  icon: const Icon(Icons.ios_share, size: 18),
                )
              : OutlinedButton.icon(
                  onPressed: _filteredJobs.isEmpty
                      ? null
                      : () => _exportCsv(shareContext: shareContext),
                  icon: const Icon(Icons.ios_share, size: 15),
                  label: const Text('EXPORT CSV'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.onSurface,
                    side: BorderSide(color: colors.outline),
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
        );
        final textFilter = TextField(
          controller: _filterController,
          onChanged: (_) => setState(() => _page = 1),
          style: TextStyle(color: colors.onSurface, fontSize: 11),
          decoration: _lightInputDecoration(
            'Filter title, company, or location…',
            Icons.search,
          ),
        );
        final arrangementFilter = SizedBox(
          width: 136,
          child: DropdownButtonFormField<String>(
            key: ValueKey('arrangement-$_arrangement'),
            initialValue: _arrangement,
            isExpanded: true,
            decoration: _lightInputDecoration(
              null,
              Icons.work_outline,
            ).copyWith(labelText: 'Arrangement'),
            style: TextStyle(color: colors.onSurface, fontSize: 10),
            items: ['All', 'Remote', 'Hybrid', 'On-site']
                .map(
                  (value) => DropdownMenuItem(value: value, child: Text(value)),
                )
                .toList(),
            onChanged: (value) {
              setState(() {
                _arrangement = value ?? 'All';
                _page = 1;
              });
            },
          ),
        );
        final sortFieldFilter = SizedBox(
          width: 136,
          child: DropdownButtonFormField<JobSortField>(
            key: ValueKey('sort-field-$_sortField'),
            initialValue: _sortField,
            isExpanded: true,
            decoration: _lightInputDecoration(
              null,
              Icons.sort,
            ).copyWith(labelText: 'Sort by'),
            style: TextStyle(color: colors.onSurface, fontSize: 10),
            items: const [
              DropdownMenuItem(
                value: JobSortField.postedTime,
                child: Text('Posted time'),
              ),
              DropdownMenuItem(
                value: JobSortField.title,
                child: Text('Job title'),
              ),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _sortField = value;
                _page = 1;
              });
            },
          ),
        );
        final sortDirectionFilter = SizedBox(
          width: 136,
          child: DropdownButtonFormField<JobSortDirection>(
            key: ValueKey('sort-direction-$_sortDirection'),
            initialValue: _sortDirection,
            isExpanded: true,
            decoration: _lightInputDecoration(
              null,
              _sortDirection == JobSortDirection.ascending
                  ? Icons.arrow_upward
                  : Icons.arrow_downward,
            ).copyWith(labelText: 'Order'),
            style: TextStyle(color: colors.onSurface, fontSize: 10),
            items: const [
              DropdownMenuItem(
                value: JobSortDirection.ascending,
                child: Text('Ascending'),
              ),
              DropdownMenuItem(
                value: JobSortDirection.descending,
                child: Text('Descending'),
              ),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _sortDirection = value;
                _page = 1;
              });
            },
          ),
        );

        return ColoredBox(
          color: colors.surface,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  compact ? 12 : 15,
                  horizontalPadding,
                  10,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: summary),
                    const SizedBox(width: 10),
                    exportButton,
                  ],
                ),
              ),
              if (result.warnings.isNotEmpty)
                Container(
                  width: double.infinity,
                  margin: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    0,
                    horizontalPadding,
                    8,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 15,
                        color: colors.onSecondaryContainer,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Some keyword pages could not be read; available results are shown.',
                          maxLines: compact ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.onSecondaryContainer,
                            fontSize: 9,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  8,
                  horizontalPadding,
                  8,
                ),
                decoration: BoxDecoration(
                  border: Border.symmetric(
                    horizontal: BorderSide(color: colors.outlineVariant),
                  ),
                ),
                child: inlineFilters
                    ? Row(
                        children: [
                          Expanded(child: textFilter),
                          const SizedBox(width: 8),
                          arrangementFilter,
                          const SizedBox(width: 8),
                          sortFieldFilter,
                          const SizedBox(width: 8),
                          sortDirectionFilter,
                          const SizedBox(width: 10),
                          Text(
                            '${_filteredJobs.length} shown',
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: textFilter),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: _showResultFilters,
                                icon: const Icon(Icons.tune, size: 17),
                                label: const Text('Filters'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${_filteredJobs.length} shown · $_arrangement · $_sortDescription',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 8.5,
                            ),
                          ),
                        ],
                      ),
              ),
              if (!compact) const _ResultHeader(),
              Expanded(
                child: _visibleJobs.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'No roles match these filters.',
                              style: TextStyle(
                                color: colors.onSurface,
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
                        controller: _resultsScrollController,
                        thumbVisibility: !compact,
                        trackVisibility: !compact,
                        interactive: !compact,
                        thickness: 11,
                        radius: const Radius.circular(10),
                        child: ListView.separated(
                          controller: _resultsScrollController,
                          primary: false,
                          padding: EdgeInsets.only(right: compact ? 0 : 12),
                          itemCount: _visibleJobs.length,
                          separatorBuilder: (_, _) =>
                              Divider(height: 1, color: colors.outlineVariant),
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
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 12 : 22,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: colors.outlineVariant),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      OutlinedButton(
                        onPressed: _page == 1
                            ? null
                            : () => setState(() => _page -= 1),
                        child: Text(compact ? '←' : '← Previous'),
                      ),
                      Text(
                        compact
                            ? '$_page / $_pageCount'
                            : 'Page $_page of $_pageCount · 100 per page',
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 10,
                        ),
                      ),
                      OutlinedButton(
                        onPressed: _page == _pageCount
                            ? null
                            : () => setState(() => _page += 1),
                        child: Text(compact ? '→' : 'Next →'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  InputDecoration _lightInputDecoration(String? hint, IconData icon) {
    final colors = Theme.of(context).colorScheme;
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: colors.onSurfaceVariant, fontSize: 10),
      prefixIcon: Icon(icon, size: 16, color: colors.tertiary),
      isDense: true,
      filled: true,
      fillColor: colors.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.tertiary),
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

class _CopyrightBar extends StatelessWidget {
  const _CopyrightBar();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: AppColors.deep,
          border: Border(top: BorderSide(color: AppColors.teal)),
        ),
        child: const Text(
          'Copyright TOMMY PEYEI',
          style: TextStyle(
            color: AppColors.lime,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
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
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: colors.outlineVariant),
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: TextStyle(
              color: colors.tertiary,
              fontSize: 9,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: TextStyle(
            color: colors.onSurfaceVariant,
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
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 27,
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: colors.outlineVariant,
    );
  }
}

class _ResultHeader extends StatelessWidget {
  const _ResultHeader();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final style = TextStyle(
      color: colors.onSurfaceVariant,
      fontSize: 7,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.9,
    );
    return Container(
      height: 33,
      padding: const EdgeInsets.only(left: 51, right: 25),
      decoration: BoxDecoration(
        border: Border.symmetric(
          horizontal: BorderSide(color: colors.outlineVariant),
        ),
      ),
      child: Row(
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
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 620) return _buildCompactRow(context);
        return _buildWideRow(context);
      },
    );
  }

  Widget _buildCompactRow(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final matchedKeywords = prioritizedMatchedKeywords(job.matchedKeywords);
    final hiddenKeywordCount =
        job.matchedKeywords.length - matchedKeywords.length;
    return Container(
      constraints: const BoxConstraints(minHeight: 122),
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Text(
              number.toString().padLeft(2, '0'),
              style: const TextStyle(color: Color(0xFF9AA7A3), fontSize: 8),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  children: [
                    _Tag(text: job.relevanceLabel, muted: true),
                    ...matchedKeywords.map((keyword) => _Tag(text: keyword)),
                    if (hiddenKeywordCount > 0)
                      _Tag(text: '+$hiddenKeywordCount', muted: true),
                    if (job.arrangement.isNotEmpty)
                      _Tag(text: job.arrangement, muted: true),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  job.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.25,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  job.company.isEmpty ? 'Company not listed' : job.company,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.tertiary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  job.location,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 9,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${job.relativeAge()} · ${job.malaysiaDateTimeDisplay}',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${job.salary.isEmpty ? 'Salary not listed' : job.salary} · '
                  '${job.workType.isEmpty ? 'Work type not listed' : job.workType}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.onSurfaceVariant, fontSize: 8),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 38,
            height: 38,
            child: IconButton.outlined(
              onPressed: onOpen,
              tooltip: 'Open on JobStreet',
              icon: const Icon(Icons.north_east, size: 16),
              style: IconButton.styleFrom(
                foregroundColor: colors.onSurface,
                side: BorderSide(color: colors.outlineVariant),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWideRow(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final matchedKeywords = prioritizedMatchedKeywords(job.matchedKeywords);
    final hiddenKeywordCount =
        job.matchedKeywords.length - matchedKeywords.length;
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
                    _Tag(text: job.relevanceLabel, muted: true),
                    ...matchedKeywords.map((keyword) => _Tag(text: keyword)),
                    if (hiddenKeywordCount > 0)
                      _Tag(text: '+$hiddenKeywordCount', muted: true),
                    if (job.arrangement.isNotEmpty)
                      _Tag(text: job.arrangement, muted: true),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  job.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurface,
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
                  style: TextStyle(
                    color: colors.tertiary,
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
                  style: TextStyle(color: colors.onSurfaceVariant, fontSize: 8),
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
              style: TextStyle(
                color: colors.onSurfaceVariant,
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
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  job.malaysiaDateTimeDisplay,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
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
                foregroundColor: colors.onSurface,
                side: BorderSide(color: colors.outlineVariant),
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
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: muted
            ? colors.surfaceContainerHighest
            : colors.tertiaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: muted ? colors.onSurfaceVariant : colors.onTertiaryContainer,
          fontSize: 6,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _CoverageFilterChip extends StatelessWidget {
  const _CoverageFilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      labelStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
    );
  }
}
