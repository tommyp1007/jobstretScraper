import 'package:flutter_test/flutter_test.dart';
import 'package:jobscout_my/main.dart';

void main() {
  testWidgets('renders the JobScout search screen', (tester) async {
    await tester.pumpWidget(const JobScoutApp());

    expect(find.text('JobScout '), findsOneWidget);
    expect(find.text('What are you looking for?'), findsOneWidget);
    expect(find.text('Your shortlist starts here.'), findsOneWidget);
    expect(find.text('Software Engineer'), findsOneWidget);
  });
}
