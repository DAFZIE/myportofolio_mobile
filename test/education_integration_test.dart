import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:myportofolio_mobile/main.dart';
import 'package:myportofolio_mobile/models/education.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/screens/education_detail_screen.dart';
import 'package:myportofolio_mobile/screens/login_screen.dart';

final record = <String, dynamic>{
  'id': 'education-id',
  'title': 'Universitas Indonesia',
  'description': 'Ilmu Komputer',
  'level': 'S1',
  'started_at': '2025-08-01T00:00:00Z',
  'ended_at': null,
  'star_count': 2,
  'is_starred': false,
  'starred_by_names': 'Alice, Bob',
};

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  test(
    'Education JSON defaults and public GET/authenticated POST contract',
    () async {
      final minimal = Map<String, dynamic>.of(record)
        ..remove('ended_at')
        ..remove('star_count')
        ..remove('is_starred')
        ..remove('starred_by_names');
      final education = Education.fromJson(minimal);
      expect(education.endedAt, isNull);
      expect(education.starCount, 0);
      expect(education.isStarred, isFalse);
      expect(education.starredByNames, '');
      expect(
        education.toJson().keys,
        unorderedEquals([
          'title',
          'description',
          'level',
          'started_at',
          'ended_at',
        ]),
      );
      final api = ApiClient(
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/education/');
          if (request.method == 'GET') {
            expect(request.headers.containsKey('Authorization'), isFalse);
            return http.Response(jsonEncode([record]), 200);
          }
          expect(request.headers['Authorization'], 'Token secret');
          expect(jsonDecode(request.body), education.toJson());
          return http.Response(jsonEncode(record), 201);
        }),
      );
      addTearDown(api.close);
      expect((await api.getEducations()).single.starCount, 2);
      expect(
        (await api.createEducation(education, token: 'secret')).id,
        'education-id',
      );
    },
  );

  testWidgets(
    'Public Education list retries, refreshes, and opens all detail fields',
    (tester) async {
      var count = 0;
      final api = ApiClient(
        client: MockClient((request) async {
          count++;
          expect(request.headers.containsKey('Authorization'), isFalse);
          if (count == 1) return http.Response('error', 500);
          return http.Response(jsonEncode(count == 2 ? [] : [record]), 200);
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(MyApp(apiClient: api));
      await tapText(tester, 'Lihat Pendidikan');
      await tapText(tester, 'Retry');
      expect(find.text('Belum ada pendidikan.'), findsOneWidget);
      await tester.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      await tapText(tester, 'Universitas Indonesia');
      expect(find.byType(EducationDetailScreen), findsOneWidget);
      for (final text in [
        'Ilmu Komputer',
        'Jenjang: S1',
        'Tanggal selesai: Masih berlangsung',
        'ID: education-id',
        'Jumlah bintang: 2',
        'Dibintangi: Tidak',
        'Dibintangi oleh: Alice, Bob',
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      expect(count, 3);
    },
  );

  testWidgets('Both Education creation entry points require login', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tapText(tester, 'Tambah Pendidikan');
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    tester.state<ScaffoldState>(find.byType(Scaffold).last).openDrawer();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Tambah Pendidikan'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
