import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/firebase_config_service.dart';
import '../utils/logger.dart';

/// Pantalla para conectar la app con el proyecto Firebase DEL USUARIO.
///
/// Se muestra en el primer arranque (sin conexión guardada) y también desde
/// Ajustes para cambiar o rehacer la conexión. No necesita Firebase para
/// funcionar: guarda la configuración y avisa con [onConfigured], que es
/// quien inicializa Firebase y reconstruye la raíz de la app.
class FirebaseSetupScreen extends StatefulWidget {
  final Future<void> Function(UserFirebaseConfig config) onConfigured;
  final bool firstRun;
  final String? initialError;

  const FirebaseSetupScreen({
    super.key,
    required this.onConfigured,
    this.firstRun = true,
    this.initialError,
  });

  @override
  State<FirebaseSetupScreen> createState() => _FirebaseSetupScreenState();
}

class _FirebaseSetupScreenState extends State<FirebaseSetupScreen> {
  final _jsonController = TextEditingController();
  final _apiKeyController = TextEditingController();
  final _appIdController = TextEditingController();
  final _senderController = TextEditingController();
  final _projectIdController = TextEditingController();
  final _authDomainController = TextEditingController();
  final _bucketController = TextEditingController();

  String? _error;
  bool _busy = false;
  UserFirebaseConfig? _detected;

  @override
  void initState() {
    super.initState();
    _error = widget.initialError;
    _loadStoredIntoForm();
  }

  Future<void> _loadStoredIntoForm() async {
    if (widget.firstRun) return;
    final saved = await FirebaseConfigStorage.load();
    if (saved == null || !mounted) return;
    setState(() {
      _detected = saved;
      _apiKeyController.text = saved.apiKey;
      _appIdController.text = saved.appId;
      _senderController.text = saved.messagingSenderId;
      _projectIdController.text = saved.projectId;
      _authDomainController.text = saved.authDomain ?? '';
      _bucketController.text = saved.storageBucket ?? '';
    });
  }

  @override
  void dispose() {
    _jsonController.dispose();
    _apiKeyController.dispose();
    _appIdController.dispose();
    _senderController.dispose();
    _projectIdController.dispose();
    _authDomainController.dispose();
    _bucketController.dispose();
    super.dispose();
  }

  Future<void> _save(UserFirebaseConfig config) async {
    final errores = validateUserFirebaseConfig(config);
    if (errores.isNotEmpty) {
      setState(() {
        _error = errores.join('\n');
        _detected = config.normalized();
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _detected = config.normalized();
    });
    try {
      await FirebaseConfigStorage.save(config);
      await widget.onConfigured(config.normalized());
    } catch (e) {
      Logger.error('Error guardando la conexión Firebase', error: e, tag: 'SETUP');
      if (mounted) {
        setState(() {
          _error =
              'He guardado los datos, pero Firebase no ha aceptado la conexión.\n'
              'Revisa que el proyecto exista y que la configuración sea de ese proyecto.\n'
              'Detalle: $e';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _usePastedJson() {
    try {
      final config = parseFirebaseConfigJson(_jsonController.text);
      setState(() => _detected = config);
      _save(config);
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  void _useManualFields() {
    final config = UserFirebaseConfig(
      apiKey: _apiKeyController.text,
      appId: _appIdController.text,
      messagingSenderId: _senderController.text,
      projectId: _projectIdController.text,
      authDomain: _authDomainController.text.trim().isEmpty
          ? null
          : _authDomainController.text,
      storageBucket: _bucketController.text.trim().isEmpty
          ? null
          : _bucketController.text,
    );
    _save(config);
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData('text/plain');
    final texto = data?.text ?? '';
    if (!mounted) return;
    if (texto.trim().isEmpty) {
      setState(() => _error = 'El portapapeles está vacío.');
      return;
    }
    setState(() {
      _jsonController.text = texto;
      _error = null;
    });
  }

  Future<void> _importFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json', 'txt'],
        withData: true,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      final file = result.files.first;
      // withData: true trae los bytes en todas las plataformas (web incluida),
      // que es lo que necesitamos para un JSON pequeño de configuración.
      final texto = file.bytes != null ? utf8.decode(file.bytes!) : null;
      if (texto == null || texto.trim().isEmpty) {
        setState(() => _error = 'No he podido leer ese archivo.');
        return;
      }
      setState(() {
        _jsonController.text = texto;
        _error = null;
      });
      _usePastedJson();
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'No he podido abrir el archivo: $e');
      }
    }
  }

  Widget _campo(TextEditingController controller, String label,
      {String? hint, bool optional = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: optional ? '$label (opcional)' : label,
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
        autocorrect: false,
        enableSuggestions: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paqueteDistinto = _detected?.androidPackageName != null &&
        _detected!.androidPackageName != kMunipayAndroidPackage;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.firstRun ? 'Conecta tu Firebase' : 'Cambiar conexión'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'MuniPay no tiene servidor propio: funciona con TU proyecto de Firebase '
            '(gratuito). Tus datos quedan en tu Firebase, no en el de nadie más.',
            style: TextStyle(fontSize: 15),
          ),
          const SizedBox(height: 12),
          const Text(
            'Pasos rápidos:\n'
            '1. Crea un proyecto gratis en console.firebase.google.com\n'
            '2. Añade una app web (y una Android si vas a usar el APK) y copia su configuración.\n'
            '3. Pégala aquí. Si aún no desplegaste las reglas de seguridad, hazlo con el script '
            'deploy-firebase de la carpeta scripts (ver el README).',
            style: TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 16),
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Text(_error!,
                  style: TextStyle(color: Colors.red.shade900, fontSize: 14)),
            ),
            const SizedBox(height: 16),
          ],
          if (_detected != null) ...[
            Card(
              color: Colors.green.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Proyecto detectado: ${_detected!.projectId}\n'
                  'appId: ${_detected!.appId}'
                  '${_detected!.androidPackageName != null ? '\nPaquete Android del archivo: ${_detected!.androidPackageName}' : ''}',
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (paqueteDistinto) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade300),
              ),
              child: Text(
                'Ojo: ese google-services.json es para el paquete ${_detected!.androidPackageName} '
                'y esta app es $kMunipayAndroidPackage. El correo funcionará igual, pero para '
                '«Continuar con Google» en Android crea en Firebase una app Android con el '
                'paquete $kMunipayAndroidPackage (y registra la huella SHA-1 de esta APK).',
                style: const TextStyle(fontSize: 14),
              ),
            ),
            const SizedBox(height: 16),
          ],
          const Text('Pega la configuración de tu proyecto',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
            controller: _jsonController,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'JSON de la app web o google-services.json',
              hintText: '{"apiKey": "AIza…", "authDomain": "tu-proyecto.firebaseapp.com", …}',
              border: OutlineInputBorder(),
            ),
            autocorrect: false,
            enableSuggestions: false,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : _pasteFromClipboard,
                icon: const Icon(Icons.content_paste),
                label: const Text('Pegar'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _importFile,
                icon: const Icon(Icons.upload_file),
                label: const Text('Importar archivo'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: _busy ? null : _usePastedJson,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check),
            label: const Text('Comprobar y guardar'),
          ),
          const SizedBox(height: 24),
          const Text('O rellena los datos a mano',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          _campo(_apiKeyController, 'Clave de API (apiKey)'),
          _campo(_appIdController, 'Identificador de la app (appId)',
              hint: '1:123456789012:web:abc123…'),
          _campo(_senderController, 'Número de proyecto (messagingSenderId)'),
          _campo(_projectIdController, 'ID del proyecto (projectId)',
              hint: 'mi-equipo-12345'),
          _campo(_authDomainController, 'Dominio de autenticación (authDomain)',
              hint: 'mi-equipo-12345.firebaseapp.com', optional: true),
          _campo(_bucketController, 'Bucket de Storage (storageBucket)',
              hint: 'mi-equipo-12345.firebasestorage.app', optional: true),
          ElevatedButton.icon(
            onPressed: _busy ? null : _useManualFields,
            icon: const Icon(Icons.check),
            label: const Text('Comprobar y guardar'),
          ),
          const SizedBox(height: 16),
          const Text(
            'Estos datos son públicos (identifican tu proyecto; no dan acceso a tus datos). '
            'Se guardan solo en este dispositivo. Lo que protege tus datos son las reglas de '
            'seguridad que despliegas en tu proyecto.',
            style: TextStyle(fontSize: 13, color: Colors.black54),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
