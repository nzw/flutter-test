class AppLogger {
  static void info(String message) {
    // シンプルな置き換え。必要に応じて外部ログへ
    // ignore: avoid_print
    print('[INFO] $message');
  }

  static void error(String message, [Object? err, StackTrace? st]) {
    // ignore: avoid_print
    print('[ERROR] $message ${err != null ? 'err=$err' : ''}');
    if (st != null) {
      // ignore: avoid_print
      print(st);
    }
  }
}


