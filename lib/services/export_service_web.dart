import 'dart:convert';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

/// Descarga un archivo CSV en el navegador web
Future<void> downloadCSV(String csv, String filename) async {
  final bytes = utf8.encode(csv);
  final blobParts = <JSAny>[bytes.toJS].toJS;
  final blob = web.Blob(blobParts, web.BlobPropertyBag(type: 'text/csv'));
  final url = web.URL.createObjectURL(blob);
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = filename
    ..style.display = 'none';

  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
}
