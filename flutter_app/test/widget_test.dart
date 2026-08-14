import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobscout_my/jobstreet_scraper.dart';
import 'package:jobscout_my/main.dart';

void main() {
  testWidgets('renders the JobScout search screen', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const JobScoutApp());

    expect(find.text('JobScout '), findsOneWidget);
    expect(find.text('What are you looking for?'), findsOneWidget);
    expect(find.text('Your shortlist starts here.'), findsOneWidget);
    expect(find.text('Software Engineer'), findsOneWidget);
    final chip = tester.widget<InputChip>(
      find.widgetWithText(InputChip, 'Software Engineer'),
    );
    expect(chip.backgroundColor, AppColors.lime);
    expect(chip.labelStyle?.color, AppColors.deep);
    expect(defaultJobKeywords, const [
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
    ]);
    await tester.scrollUntilVisible(
      find.text('21/30 keywords'),
      350,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('21/30 keywords'), findsOneWidget);
    expect(find.text('Whole Malaysia'), findsOneWidget);
    expect(find.text('Copyright TOMMY PEYEI'), findsOneWidget);
  });

  testWidgets('uses phone-friendly Search and Results tabs', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const JobScoutApp());

    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Results'), findsOneWidget);
    expect(find.text('What are you looking for?'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Results'));
    await tester.pumpAndSettle();

    expect(find.text('Your shortlist starts here.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens mobile Results as soon as a search starts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final scraper = _ControlledScraper();

    await tester.pumpWidget(JobScoutApp(scraper: scraper));
    await tester.scrollUntilVisible(
      find.text('Find the latest jobs'),
      500,
      scrollable: find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.tap(find.text('Find the latest jobs'));
    await tester.pump(const Duration(milliseconds: 400));

    final tabBar = tester.widget<TabBar>(find.byType(TabBar));
    expect(tabBar.controller?.index, 1);
    expect(scraper.searchCalls, 1);
    expect(tester.takeException(), isNull);

    scraper.complete(
      jobs: [_job('result', 'Flutter Developer', DateTime.now().toUtc())],
    );
    await tester.pumpAndSettle();
    expect(find.text('Posted time'), findsOneWidget);
    expect(find.text('Descending'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('sorts jobs by posted time or title in either direction', () {
    final jobs = [
      _job('middle', 'beta Developer', DateTime.utc(2026, 8, 12)),
      _job('newest', 'Zebra Engineer', DateTime.utc(2026, 8, 14)),
      _job('oldest', 'alpha Tester', DateTime.utc(2026, 8, 8)),
    ];

    expect(JobstreetScraper.lookbackDays, 7);
    expect(
      sortJobListings(
        jobs,
        field: JobSortField.postedTime,
        direction: JobSortDirection.descending,
      ).map((job) => job.id),
      ['newest', 'middle', 'oldest'],
    );
    expect(
      sortJobListings(
        jobs,
        field: JobSortField.postedTime,
        direction: JobSortDirection.ascending,
      ).map((job) => job.id),
      ['oldest', 'middle', 'newest'],
    );
    expect(
      sortJobListings(
        jobs,
        field: JobSortField.title,
        direction: JobSortDirection.ascending,
      ).map((job) => job.id),
      ['oldest', 'middle', 'newest'],
    );
    expect(
      sortJobListings(
        jobs,
        field: JobSortField.title,
        direction: JobSortDirection.descending,
      ).map((job) => job.id),
      ['newest', 'middle', 'oldest'],
    );
  });

  test('formats precise relative posting ages in Malaysia time', () {
    final listedAt = DateTime.utc(2026, 8, 11, 4);
    final job = JobListing(
      id: '1',
      title: 'Software Engineer',
      company: 'Example',
      location: 'Malaysia',
      salary: '',
      teaser: '',
      listingDate: listedAt,
      listingDateDisplay: 'Today',
      workType: 'Full time',
      arrangement: '',
      classification: '',
      url: 'https://my.jobstreet.com/job/1',
      matchedKeywords: ['Software Engineer'],
    );

    expect(
      job.relativeAge(now: listedAt.add(const Duration(seconds: 8))),
      'A few seconds ago',
    );
    expect(
      job.relativeAge(now: listedAt.add(const Duration(minutes: 1))),
      '1 minute ago',
    );
    expect(
      job.relativeAge(now: listedAt.add(const Duration(days: 2))),
      '2 days ago',
    );
    expect(job.malaysiaDateTimeDisplay, '11/08 12:00 PM');
  });

  test(
    'accepts only verified Malaysian locations and enforces the requested area',
    () {
      const policy = ListingMatchPolicy();
      final kuchingJob = <String, dynamic>{
        'locations': [
          {
            'countryCode': 'MY',
            'label': 'Kuching, Sarawak',
            'seoHierarchy': [
              {'contextualName': 'Kuching Sarawak'},
              {'contextualName': 'Sarawak'},
            ],
          },
        ],
      };
      final singaporeJob = <String, dynamic>{
        'locations': [
          {'countryCode': 'SG', 'label': 'Singapore'},
        ],
      };

      expect(policy.matchesRequestedLocation(kuchingJob, ''), isTrue);
      expect(
        policy.matchesRequestedLocation(kuchingJob, 'whole Malaysia'),
        isTrue,
      );
      expect(
        policy.matchesRequestedLocation(kuchingJob, 'Kuching, Sarawak'),
        isTrue,
      );
      expect(policy.matchesRequestedLocation(kuchingJob, 'Selangor'), isFalse);
      expect(
        policy.matchesRequestedLocation(singaporeJob, 'Malaysia'),
        isFalse,
      );

      const nationwideLocations = [
        'Johor Bahru, Johor',
        'Alor Setar, Kedah',
        'Kota Bharu, Kelantan',
        'Melaka',
        'Seremban, Negeri Sembilan',
        'Kuantan, Pahang',
        'George Town, Penang',
        'Ipoh, Perak',
        'Kangar, Perlis',
        'Kota Kinabalu, Sabah',
        'Kuching, Sarawak',
        'Shah Alam, Selangor',
        'Kuala Terengganu, Terengganu',
        'Kuala Lumpur',
        'Labuan',
        'Putrajaya',
      ];
      for (final location in nationwideLocations) {
        final job = <String, dynamic>{
          'locations': [
            {'countryCode': 'MY', 'label': location},
          ],
        };
        expect(
          policy.matchesRequestedLocation(job, 'Whole Malaysia'),
          isTrue,
          reason: '$location must be included in a nationwide search.',
        );
      }
    },
  );

  test(
    'includes strongly related roles but keeps direct-only matching strict',
    () {
      const policy = ListingMatchPolicy();
      final relatedJob = <String, dynamic>{
        'title': 'Mobile Application Engineer',
        'teaser': 'Build cross-platform apps for customers.',
        'roleId': 'mobile-application-engineer',
        'bulletPoints': <String>[],
        'classifications': [
          {
            'classification': {
              'description': 'Information & Communication Technology',
            },
            'subclassification': {'description': 'Engineering - Software'},
          },
        ],
      };

      expect(
        policy.assessRelevance(relatedJob, 'Flutter', strictTitle: false),
        isNotNull,
      );
      expect(
        policy.assessRelevance(relatedJob, 'Flutter', strictTitle: true),
        isNull,
      );
      expect(
        policy.assessRelevance(
          relatedJob,
          'Mobile Engineer',
          strictTitle: true,
        ),
        isNotNull,
      );
    },
  );
}

JobListing _job(String id, String title, DateTime listingDate) {
  return JobListing(
    id: id,
    title: title,
    company: 'Example',
    location: 'Malaysia',
    salary: '',
    teaser: '',
    listingDate: listingDate,
    listingDateDisplay: '',
    workType: 'Full time',
    arrangement: 'On-site',
    classification: '',
    url: 'https://my.jobstreet.com/job/$id',
    matchedKeywords: [title],
  );
}

class _ControlledScraper extends JobstreetScraper {
  final _completer = Completer<SearchResult>();
  int searchCalls = 0;

  @override
  Future<SearchResult> search(
    SearchRequest request, {
    SearchProgressCallback? onProgress,
  }) {
    searchCalls += 1;
    return _completer.future;
  }

  void complete({List<JobListing> jobs = const []}) {
    _completer.complete(
      SearchResult(
        jobs: jobs,
        completedAt: DateTime.now(),
        successfulRequests: 1,
        failedRequests: 0,
        warnings: const [],
      ),
    );
  }
}
