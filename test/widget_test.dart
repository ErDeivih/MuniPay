import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:munipay/models/models.dart';
import 'package:munipay/utils/constants.dart';
import 'package:munipay/utils/validators.dart';
import 'package:munipay/widgets/common_widgets.dart';

// Pruebas que no necesitan Firebase: validadores, modelos y widgets comunes.
// Las reglas de seguridad de Firestore/Storage se prueban aparte con el
// emulador: ver test-rules/.
void main() {
  group('Validators', () {
    test('correo', () {
      expect(Validators.validateEmail('ana@example.com'), isNull);
      expect(Validators.validateEmail('ana@'), isNotNull);
      expect(Validators.validateEmail('  '), isNotNull);
      expect(Validators.validateEmail(null), isNotNull);
    });

    test('contraseña mínima', () {
      expect(Validators.validatePassword('123456'), isNull);
      expect(Validators.validatePassword('12345'), isNotNull);
      expect(Validators.validatePassword(''), isNotNull);
    });

    test('monto', () {
      expect(Validators.validateMonto('2.50'), isNull);
      expect(Validators.validateMonto('0'), isNotNull);
      expect(Validators.validateMonto('-1'), isNotNull);
      expect(Validators.validateMonto('abc'), isNotNull);
      expect(Validators.validateMonto('10', max: 5), isNotNull);
    });

    test('código de invitación: 8 caracteres (6 en equipos antiguos)', () {
      expect(Validators.validateInvitationCode('AB12CD34'), isNull);
      expect(Validators.validateInvitationCode('AB12CD'), isNull);
      expect(Validators.validateInvitationCode('AB12'), isNotNull);
      expect(Validators.validateInvitationCode('AB12CD3456'), isNotNull);
      expect(Validators.validateInvitationCode('AB 2CD34'), isNotNull);
      expect(AppConstants.invitationCodeLength, 8);
    });
  });

  group('Modelos', () {
    test('TeamMember distingue admin y jugador', () {
      TeamMember build(String rol) => TeamMember(
            id: 't1_u1',
            teamId: 't1',
            userId: 'u1',
            rol: rol,
            estado: 'activo',
            joinedAt: DateTime(2026, 1, 1),
            userName: 'Ana',
            userEmail: 'ana@example.com',
          );

      expect(build('admin').isAdmin, isTrue);
      expect(build('jugador').isAdmin, isFalse);
      expect(build('jugador').isActive, isTrue);
      expect(build('admin').toFirestore()['rol'], 'admin');
    });
  });

  group('Widgets comunes', () {
    testWidgets('CustomButton llama a onPressed y se bloquea al cargar',
        (tester) async {
      var pulsado = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: CustomButton(text: 'Guardar', onPressed: () => pulsado++),
        ),
      ));
      await tester.tap(find.text('Guardar'));
      expect(pulsado, 1);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: CustomButton(
              text: 'Guardar', isLoading: true, onPressed: () => pulsado++),
        ),
      ));
      await tester.tap(find.byType(ElevatedButton));
      expect(pulsado, 1);
    });

    testWidgets('CustomTextField muestra el error del validador', (tester) async {
      final formKey = GlobalKey<FormState>();
      final controller = TextEditingController();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Form(
            key: formKey,
            child: CustomTextField(
              label: 'Correo',
              controller: controller,
              validator: Validators.validateEmail,
            ),
          ),
        ),
      ));

      expect(formKey.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('El correo electrónico es requerido'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'ana@example.com');
      expect(formKey.currentState!.validate(), isTrue);
    });
  });
}
