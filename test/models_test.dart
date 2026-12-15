import 'package:flutter_test/flutter_test.dart';
import 'package:munipay/models/models.dart';

void main() {
  group('Modelos desde JSON de la API', () {
    test('Team y TeamMember', () {
      final team = Team.fromMap({
        'id': 't1',
        'nombre': 'Atlético Demo',
        'creadoPor': 'u1',
        'createdAt': '2026-12-01T10:00:00.000Z',
        'invitationCode': 'DEMO2026',
        'invitationActive': true,
        'acceptingMembers': true,
        'photoUrl': null,
        'photoPath': null,
      });
      expect(team.nombre, 'Atlético Demo');
      expect(team.invitationCode, 'DEMO2026');
      expect(team.createdAt.year, 2026);

      final member = TeamMember.fromMap({
        'id': 't1_u1',
        'teamId': 't1',
        'userId': 'u1',
        'rol': 'admin',
        'estado': 'activo',
        'joinedAt': '2026-12-01T10:00:00.000Z',
        'userName': 'Alba Responsable',
        'userEmail': 'demo@munipay.local',
      });
      expect(member.isAdmin, isTrue);
      expect(member.isActive, isTrue);
    });

    test('Fine, Payment, Sanction y TeamExpense', () {
      final fine = Fine.fromMap({
        'id': 'f1',
        'teamId': 't1',
        'jugadorId': 'u1',
        'monto': 2.5,
        'montoPagado': 1.0,
        'montoPendiente': 1.5,
        'estado': 'parcial',
        'createdAt': '2026-12-01T10:00:00.000Z',
        'creadoPor': 'admin',
        'jugadorName': 'Jugador Demo',
        'sancionName': 'Llegar tarde',
        'cantidadMultiplicador': 15,
        'detalleCalculo': 'Base + 15 minutos',
      });
      expect(fine.montoPendiente, 1.5);
      expect(fine.jugadorId, 'u1');
      expect(fine.tempPlayerId, isNull);
      expect(fine.isPendiente, isFalse);

      final payment = Payment.fromMap({
        'id': 'p1',
        'fineId': 'f1',
        'teamId': 't1',
        'jugadorId': 'u1',
        'montoPagado': 1.25,
        'fechaPago': '2026-12-02T10:00:00.000Z',
        'registradoPor': 'admin',
        'jugadorName': 'Jugador Demo',
      });
      expect(payment.montoPagado, 1.25);
      expect(payment.jugadorId, 'u1');

      final sanction = Sanction.fromMap({
        'id': 's1',
        'teamId': 't1',
        'nombre': 'Llegar tarde',
        'monto': 1.0,
        'createdAt': '2026-12-01T10:00:00.000Z',
        'tieneMultiplicador': true,
        'unidadMultiplicador': 'minutos',
        'valorMultiplicador': 0.1,
      });
      expect(sanction.tieneMultiplicador, isTrue);
      expect(sanction.valorMultiplicador, 0.1);

      final expense = TeamExpense.fromMap({
        'id': 'e1',
        'teamId': 't1',
        'monto': 8.4,
        'concepto': 'Agua',
        'fecha': '2026-12-03T10:00:00.000Z',
        'registradoPor': 'admin',
        'registradoPorNombre': 'Alba Responsable',
      });
      expect(expense.concepto, 'Agua');
      expect(expense.monto, 8.4);
    });
  });
}
