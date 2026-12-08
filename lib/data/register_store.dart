import 'package:flutter/foundation.dart';

import '../domain/register.dart';
import '../domain/wages.dart';
import 'register_repository.dart';

/// Holds the register the app is showing and writes every change straight to
/// the device. All arithmetic and every rule live in `lib/domain`; this class
/// only hands out ids and decides when to save.
class RegisterStore extends ChangeNotifier {
  RegisterStore(this._repository, [Register initial = Register.empty])
    : _register = initial;

  final RegisterRepository _repository;
  Register _register;
  Register get register => _register;

  bool get isPersistent => _repository.isPersistent;

  /// Set when the last write could not be stored.
  String? _saveError;
  String? get saveError => _saveError;

  int _sequence = 0;

  String newId(String prefix) {
    _sequence++;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  /// Applies [change]; returns the refusal message, or null when it was done.
  Future<String?> apply(Register Function(Register) change) async {
    final Register next;
    try {
      next = change(_register);
    } on RegisterException catch (e) {
      return e.message;
    }
    _register = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok ? null : 'This device would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
    return null;
  }

  /// Records [s] as a payment. Returns the payment, or throws
  /// [RegisterException] with the reason it was refused.
  Future<Payment> pay(
    Settlement s, {
    required String date,
    PaymentMode mode = PaymentMode.cash,
    String note = '',
  }) async {
    final id = newId('pay');
    final error = await apply(
      (r) => recordPayment(
        r,
        s,
        paymentId: id,
        date: date,
        mode: mode,
        note: note,
      ),
    );
    if (error != null) throw RegisterException(error);
    return _register.entryById(id)! as Payment;
  }

  Future<void> deleteEverything() async {
    await _repository.clear();
    _register = Register.empty;
    notifyListeners();
  }
}
