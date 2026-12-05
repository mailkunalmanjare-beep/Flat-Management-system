// Browser helpers shared by admin_web and resident_app; the stub keeps VM unit tests compiling.
export 'src/web_io_stub.dart' if (dart.library.js_interop) 'src/web_io_browser.dart';
