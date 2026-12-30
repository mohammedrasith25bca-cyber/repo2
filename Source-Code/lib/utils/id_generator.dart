import 'dart:math';

/// Lightweight local ID generator without extra dependencies.
class IdGenerator {
  IdGenerator._();

  static final Random _random = Random();

  static String next({String prefix = 'id'}) {
    final micros = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final rand = _random.nextInt(1 << 24).toRadixString(36).padLeft(5, '0');
    return '${prefix}_${micros}_$rand';
  }
}
