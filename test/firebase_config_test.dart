import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:munipay/screens/firebase_setup_screen.dart';
import 'package:munipay/services/firebase_config_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Pruebas del parser/validación de la configuración Firebase que pega cada
// usuario. No necesitan Firebase real: la conexión se guarda en el
// dispositivo y Firebase.initializeApp la usa al arrancar (ver main.dart).

const _webJson = '''
{
  "apiKey": "AIzaSyEJEMPLOweb00000000000000000000",
  "authDomain": "mi-equipo-12345.firebaseapp.com",
  "projectId": "mi-equipo-12345",
  "storageBucket": "mi-equipo-12345.firebasestorage.app",
  "messagingSenderId": "123456789012",
  "appId": "1:123456789012:web:0123456789abcdef0123",
  "measurementId": "G-XXXXXXX"
}
''';

String _googleServicesJson(String paquetePropio) => jsonEncode({
      'project_info': {
        'project_number': '123456789012',
        'project_id': 'mi-equipo-12345',
        'storage_bucket': 'mi-equipo-12345.firebasestorage.app',
      },
      'client': [
        {
          'client_info': {
            'mobilesdk_app_id': '1:123456789012:android:aaaaaaaaaaaaaaaaaaaa',
            'android_client_info': {'package_name': 'com.otro.paquete'},
          },
          'api_key': [
            {'current_key': 'AIzaEJEMPLOotro00000000000000000000000'}
          ],
        },
        {
          'client_info': {
            'mobilesdk_app_id': '1:123456789012:android:bbbbbbbbbbbbbbbbbbbb',
            'android_client_info': {'package_name': paquetePropio},
          },
          'api_key': [
            {'current_key': 'AIzaEJEMPLOpropio0000000000000000000000'}
          ],
        },
      ],
    });

void main() {
  group('parseFirebaseConfigJson', () {
    test('acepta el JSON de la app web de Firebase', () {
      final config = parseFirebaseConfigJson(_webJson);
      expect(config.projectId, 'mi-equipo-12345');
      expect(config.messagingSenderId, '123456789012');
      expect(config.appId, '1:123456789012:web:0123456789abcdef0123');
      expect(validateUserFirebaseConfig(config), isEmpty);
    });

    test('en google-services.json elige el cliente de com.multas.app', () {
      final config = parseFirebaseConfigJson(_googleServicesJson('com.multas.app'));
      expect(config.appId, '1:123456789012:android:bbbbbbbbbbbbbbbbbbbb');
      expect(config.apiKey, contains('propio'));
      expect(config.androidPackageName, 'com.multas.app');
      expect(config.authDomain, 'mi-equipo-12345.firebaseapp.com');
      expect(validateUserFirebaseConfig(config), isEmpty);
    });

    test('si no hay cliente del paquete propio, usa el primero y lo avisa', () {
      final config = parseFirebaseConfigJson(_googleServicesJson('com.otra.app'));
      expect(config.androidPackageName, 'com.otro.paquete');
      expect(config.appId, contains('aaaaaaaa'));
    });

    test('acepta un fragmento Dart de FirebaseOptions pegado a mano', () {
      const dart = "FirebaseOptions(apiKey: 'AIzaEJEMPLOdart0000000000000000000', "
          "appId: '1:123456789012:web:0123456789abcdef0123', "
          "messagingSenderId: '123456789012', projectId: 'mi-equipo-12345')";
      final config = parseFirebaseConfigJson(dart);
      expect(config.projectId, 'mi-equipo-12345');
      expect(validateUserFirebaseConfig(config), isEmpty);
    });

    test('texto vacío o irreconocible da un error en español', () {
      expect(() => parseFirebaseConfigJson('  '),
          throwsA(isA<FormatException>().having((e) => e.message, 'mensaje', contains('Pega'))));
      expect(() => parseFirebaseConfigJson('esto no es una configuración'),
          throwsA(isA<FormatException>()));
    });
  });

  group('validateUserFirebaseConfig', () {
    UserFirebaseConfig base() => const UserFirebaseConfig(
          apiKey: 'AIzaEJEMPLO0000000000000000000000000',
          appId: '1:123456789012:web:0123456789abcdef0123',
          messagingSenderId: '123456789012',
          projectId: 'mi-equipo-12345',
        );

    test('detecta el número de proyecto distinto al del appId', () {
      final errores = validateUserFirebaseConfig(UserFirebaseConfig(
        apiKey: base().apiKey,
        appId: base().appId,
        messagingSenderId: '999999999999',
        projectId: 'mi-equipo-12345',
      ));
      expect(errores.join(' '), contains('no coincide'));
    });

    test('detecta appId con formato raro y clave vacía', () {
      final errores = validateUserFirebaseConfig(const UserFirebaseConfig(
        apiKey: '',
        appId: 'inventado',
        messagingSenderId: '123456789012',
        projectId: 'mi-equipo-12345',
      ));
      expect(errores.length, greaterThanOrEqualTo(2));
    });

    test('deriva dominio y bucket cuando faltan', () {
      final n = base().normalized();
      expect(n.authDomain, 'mi-equipo-12345.firebaseapp.com');
      expect(n.storageBucket, 'mi-equipo-12345.firebasestorage.app');
    });
  });

  group('FirebaseConfigStorage', () {
    test('guarda, lee y borra la conexión en el dispositivo', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await FirebaseConfigStorage.load(), isNull);

      const config = UserFirebaseConfig(
        apiKey: 'AIzaEJEMPLO0000000000000000000000000',
        appId: '1:123456789012:web:0123456789abcdef0123',
        messagingSenderId: '123456789012',
        projectId: 'mi-equipo-12345',
      );
      await FirebaseConfigStorage.save(config);
      final loaded = await FirebaseConfigStorage.load();
      expect(loaded?.projectId, 'mi-equipo-12345');
      expect(loaded?.storageBucket, 'mi-equipo-12345.firebasestorage.app');

      await FirebaseConfigStorage.clear();
      expect(await FirebaseConfigStorage.load(), isNull);
    });

    test('una conexión guardada inválida se trata como ausente', () async {
      SharedPreferences.setMockInitialValues({
        'user_firebase_config_v1': jsonEncode({
          'apiKey': '',
          'appId': 'raro',
          'messagingSenderId': '',
          'projectId': '',
        }),
      });
      expect(await FirebaseConfigStorage.load(), isNull);
    });
  });

  group('FirebaseSetupScreen', () {
    testWidgets('pegar un JSON válido guarda la conexión y avisa', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1000, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      UserFirebaseConfig? recibida;
      await tester.pumpWidget(MaterialApp(
        home: FirebaseSetupScreen(
          onConfigured: (config) async => recibida = config,
        ),
      ));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, _webJson);
      await tester.tap(find.text('Comprobar y guardar').first);
      await tester.pumpAndSettle();

      expect(recibida?.projectId, 'mi-equipo-12345');
      expect(find.textContaining('Proyecto detectado'), findsOneWidget);
      final guardada = await FirebaseConfigStorage.load();
      expect(guardada?.projectId, 'mi-equipo-12345');
    });

    testWidgets('un JSON irreconocible muestra el error y no guarda nada',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1000, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var avisos = 0;
      await tester.pumpWidget(MaterialApp(
        home: FirebaseSetupScreen(onConfigured: (_) async => avisos++),
      ));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'cualquier cosa');
      await tester.tap(find.text('Comprobar y guardar').first);
      await tester.pumpAndSettle();

      expect(avisos, 0);
      expect(find.textContaining('No he reconocido'), findsOneWidget);
      expect(await FirebaseConfigStorage.load(), isNull);
    });
  });
}
