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
