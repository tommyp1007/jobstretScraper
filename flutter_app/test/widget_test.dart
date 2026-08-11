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
}
