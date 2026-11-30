import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:myportofolio_mobile/screens/login_screen.dart';
import 'package:myportofolio_mobile/screens/education_list_screen.dart';
import 'package:provider/provider.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/screens/education_form.dart';

Finder field(String key) => find.byKey(ValueKey(key));

Future<void> save(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Simpan'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Simpan'));
  await tester.pumpAndSettle();
}

Future<void> chooseDate(WidgetTester tester, String key, DateTime date) async {
  await tester.ensureVisible(field(key));
  await tester.pumpAndSettle();
  await tester.tap(field(key));
  await tester.pumpAndSettle();
  // Pilih tanggal tertentu lewat callback kalender, lalu konfirmasi kedua dialog.
  tester
      .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
      .onDateChanged(date);
  await tester.pump();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
  expect(find.byType(TimePickerDialog), findsOneWidget);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> fillRequired(WidgetTester tester) async {
  await tester.enterText(field('title'), '<b>Universitas Indonesia</b>');
  await tester.enterText(field('description'), 'Belajar Ilmu Komputer');
  await tester.ensureVisible(field('level'));
  await tester.pumpAndSettle();
  await tester.tap(field('level'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('S1').last);
  await tester.pumpAndSettle();
  await chooseDate(tester, 'started_at', DateTime(2025, 8, 1));
}

Future<AuthState> pumpForm(WidgetTester tester, {int status = 201}) async {
  final api = ApiClient(
    client: MockClient((request) async {
      if (request.url.path.endsWith('/logout/')) return http.Response('', 204);
      if (request.url.path.endsWith('/token/')) {
        return http.Response('{"token":"new-token"}', 200);
      }
      if (request.method == 'GET') return http.Response('[]', 200);
      expect(request.headers['Authorization'], 'Token test-token');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['started_at'], endsWith('Z'));
      expect(body.containsKey('id'), isFalse);
      return http.Response(jsonEncode({...body, 'id': 'education-id'}), status);
    }),
  );
  final auth = AuthState(api, initialToken: 'test-token');
  addTearDown(api.close);
  addTearDown(auth.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider<AuthState>.value(value: auth),
      ],
      child: const MaterialApp(home: EducationFormPage()),
    ),
  );
  return auth;
}

void main() {
  testWidgets(
    'Education enforces required fields, HTML-only rejection and model length',
    (tester) async {
      await pumpForm(tester);
      await save(tester);
      expect(find.text('Nama pendidikan wajib diisi.'), findsOneWidget);
      expect(find.text('Deskripsi pendidikan wajib diisi.'), findsOneWidget);
      expect(find.text('Pilih jenjang pendidikan.'), findsOneWidget);
      expect(find.text('Tanggal mulai wajib diisi.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      await tester.enterText(field('title'), '   ');
      await tester.enterText(field('description'), '<p> </p>');
      await save(tester);
      expect(find.text('Nama pendidikan wajib diisi.'), findsOneWidget);
      expect(
        find.text('Deskripsi pendidikan tidak boleh hanya berisi tag HTML.'),
        findsOneWidget,
      );
      await tester.enterText(field('title'), 'a' * 256);
      await save(tester);
      expect(
        find.text('Nama pendidikan maksimal 255 karakter.'),
        findsOneWidget,
      );
      await tester.enterText(field('title'), 'a' * 255);
      await save(tester);
      expect(find.text('Nama pendidikan maksimal 255 karakter.'), findsNothing);
    },
  );

  testWidgets('Save remains reachable on narrow screen with keyboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await pumpForm(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    await tester.enterText(field('description'), 'Deskripsi');
    await save(tester);
    expect(find.text('Nama pendidikan wajib diisi.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Valid education saves and opens a freshly loaded list', (
    tester,
  ) async {
    await pumpForm(tester);
    await fillRequired(tester);
    await chooseDate(tester, 'ended_at', DateTime(2024, 8, 1));
    await save(tester);
    expect(
      find.text('Tanggal selesai tidak boleh sebelum tanggal mulai.'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.byTooltip('Hapus tanggal selesai'));
    await tester.tap(find.byTooltip('Hapus tanggal selesai'));
    await tester.pumpAndSettle();
    await save(tester);
    expect(find.text('Pendidikan berhasil disimpan'), findsOneWidget);
    await tester.tap(find.text('Lihat Pendidikan').last);
    await tester.pumpAndSettle();
    expect(find.byType(EducationListScreen), findsOneWidget);
    expect(find.text('Belum ada pendidikan.'), findsOneWidget);
  });

  testWidgets('401 clears session and requests login without losing inputs', (
    tester,
  ) async {
    final auth = await pumpForm(tester, status: 401);
    await fillRequired(tester);
    await save(tester);
    expect(auth.token, isNull);
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextFormField>(field('title')).controller!.text,
      '<b>Universitas Indonesia</b>',
    );
    expect(find.text('Pendidikan berhasil disimpan'), findsNothing);
  });

  testWidgets('403 shows an error and retains the authenticated session', (
    tester,
  ) async {
    final auth = await pumpForm(tester, status: 403);
    await fillRequired(tester);
    await save(tester);
    expect(auth.isLoggedIn, isTrue);
    expect(
      find.text('Akun ini tidak memiliki izin untuk menambah data. (403)'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);
  });
}
