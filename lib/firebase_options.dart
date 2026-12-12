// PLANTILLA OPCIONAL — la app ya NO usa este archivo en tiempo de ejecución.
//
// MuniPay es auto-desplegable: cada usuario conecta la app a SU proyecto de
// Firebase desde la pantalla «Conecta tu Firebase» del primer arranque
// (ver lib/services/firebase_config_service.dart). Por eso aquí no hay
// claves de ningún proyecto concreto: este archivo no debe contener el
// proyecto de nadie.
//
// Se conserva solo por si un desarrollador prefiere la vía clásica de
// compilar con su proyecto incrustado (`flutterfire configure`). Incluso
// en ese caso, la conexión que el usuario pegue en la app tiene prioridad
// sobre este archivo.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    throw UnsupportedError(
      'Sin configuración Firebase incrustada: la app pide la conexión al '
      'usuario en el primer arranque. Si eres desarrollador y quieres '
      'compilar con tu proyecto, ejecuta `flutterfire configure` y vuelve '
      'a llamar a Firebase.initializeApp con el resultado aquí.',
    );
  }
}
