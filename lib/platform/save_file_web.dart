import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Downloads [content] as a file in the browser.
Future<String> saveTextFile(String fileName, String content) async {
  final blob = web.Blob([content.toJS].toJS, web.BlobPropertyBag(type: 'application/json'));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName;
  web.document.body!.append(a);
  a.click();
  a.remove();
  web.URL.revokeObjectURL(url);
  return 'Downloads/$fileName';
}
