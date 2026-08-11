import 'dart:io';

import '../lib/jobstreet_scraper.dart';

Future<void> main() async {
  final result = await JobstreetScraper().search(
    const SearchRequest(
      keywords: ['Software Engineer'],
      location: '',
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
    stdout.writeln('Newest: ${result.jobs.first.title}');
  }
}
