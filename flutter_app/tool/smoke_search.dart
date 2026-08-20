import 'dart:io';

import 'package:jobscout_my/jobstreet_scraper.dart';

Future<void> main() async {
  final result = await JobstreetScraper().search(
    const SearchRequest(
      keywords: ['Software Engineer'],
      locations: [''],
      strictTitle: true,
      resultCap: 100,
    ),
  );

  stdout.writeln(
    'Live search returned ${result.jobs.length} jobs from '
    '${result.successfulRequests} page(s).',
  );
  if (result.jobs.isEmpty) {
    stderr.writeln('No live matching jobs were returned.');
    exitCode = 1;
  } else {
    final newest = result.jobs.reduce(
      (first, second) =>
          first.listingDate.isAfter(second.listingDate) ? first : second,
    );
    stdout.writeln(
      'Newest: ${newest.title} · ${newest.relativeAge()} · '
      '${newest.listingDate.toUtc().toIso8601String()}',
    );
    for (var index = 1; index < result.jobs.length; index += 1) {
      if (result.jobs[index - 1].listingDate.isBefore(
        result.jobs[index].listingDate,
      )) {
        stderr.writeln('Live results were not sorted newest first.');
        exitCode = 1;
        break;
      }
    }
  }
}
