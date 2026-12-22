/// The wage register itself: weavers, the designs they weave, and every line
/// written against them — yarn out, pieces in, advances, payments.
///
/// Everything is immutable. A change produces a new [Register]; the store
/// decides when to save it. Lines are kept in the order they were written, and
/// that order is what locks a line once a payment has been made after it.
library;

import 'money.dart';

/// `2026-12-08` for a calendar day. Dates are kept as plain strings so a
/// register never shifts a day across a time zone.
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

bool isIsoDate(String s) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
  if (m == null) return false;
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final d = int.parse(m.group(3)!);
  final dt = DateTime.utc(y, mo, d);
  return dt.year == y && dt.month == mo && dt.day == d;
}

/// How a design is paid: by the finished piece (a saree, a dupatta) or by
/// the metre of fabric.
enum PayUnit {
  piece('piece', 'pieces'),
  metre('metre', 'metres');

  const PayUnit(this.singular, this.plural);
  final String singular;
  final String plural;

  static PayUnit fromName(Object? name) => PayUnit.values.firstWhere(
    (u) => u.name == name,
    orElse: () => throw FormatException('unknown pay unit $name'),
  );
}

enum PaymentMode {
  cash('Cash'),
  upi('UPI'),
  bank('Bank transfer');

  const PaymentMode(this.label);
  final String label;

  static PaymentMode fromName(Object? name) => PaymentMode.values.firstWhere(
    (m) => m.name == name,
    orElse: () => PaymentMode.cash,
  );
}

/// The most that may come off an employee's wages in one wage period, as a
/// percentage of those wages: every deduction and advance recovery together.
/// What is over it waits for a later period.
///
/// Code on Wages, 2019, section 18(3) and (4), in force since 21 November
/// 2025. The Payment of Wages Act, 1936, section 7(3), had the same 50% before
/// that (75% where part went to a co-operative society), so the date of a
/// payment does not change it.
/// https://www.taxmann.com/post/blog/wages-central-rules-2026-code-on-wages-chapter-wise-guide/
const int legalDeductionCapPercent = 50;
const String legalDeductionCapSource =
    'Code on Wages, 2019, section 18, in force since 21 November 2025';

/// The register-wide parameters. Every legal number here is entered by the
/// user, because it varies by state and changes by notification.
class Settings {
  const Settings({
    this.unitName = '',
    this.minDailyWagePaise = 0,
    this.maxRecoveryPercent = legalDeductionCapPercent,
    this.nextSlipNo = 1,
  });

  /// The master weaver's, society's or unit's name, printed on every slip.
  final String unitName;

  /// The minimum daily wage the user says applies to their weavers — a
  /// state-notified figure, so it is entered, never assumed. `0` = not set,
  /// and the minimum-wage check is skipped.
  final int minDailyWagePaise;

  /// The most of one payment that may go to recovering advances, as a
  /// percentage of what the weaver earned in it. Up to
  /// [legalDeductionCapPercent] that legal limit applies on top; a higher
  /// number, for self-employed weavers, turns it off.
  final int maxRecoveryPercent;

  /// The number the next payment slip will carry.
  final int nextSlipNo;

  Settings copyWith({
    String? unitName,
    int? minDailyWagePaise,
    int? maxRecoveryPercent,
    int? nextSlipNo,
  }) => Settings(
    unitName: unitName ?? this.unitName,
    minDailyWagePaise: minDailyWagePaise ?? this.minDailyWagePaise,
    maxRecoveryPercent: maxRecoveryPercent ?? this.maxRecoveryPercent,
    nextSlipNo: nextSlipNo ?? this.nextSlipNo,
  );

  Map<String, Object?> toJson() => {
    'unitName': unitName,
    'minDailyWagePaise': minDailyWagePaise,
    'maxRecoveryPercent': maxRecoveryPercent,
    'nextSlipNo': nextSlipNo,
  };

  factory Settings.fromJson(Map<String, Object?> j) => Settings(
    unitName: _str(j['unitName']),
    minDailyWagePaise: _int(j['minDailyWagePaise']),
    maxRecoveryPercent: _int(
      j['maxRecoveryPercent'],
      fallback: legalDeductionCapPercent,
    ).clamp(0, 100),
    nextSlipNo: _int(j['nextSlipNo'], fallback: 1),
  );
}

class Weaver {
  const Weaver({
    required this.id,
    required this.name,
    this.village = '',
    this.phone = '',
    this.eShramUan = '',
    this.pehchanId = '',
  });

  final String id;
  final String name;
  final String village;
  final String phone;

  /// 12 digits, stored without spaces, or empty.
  final String eShramUan;
  final String pehchanId;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'village': village,
    'phone': phone,
    'eShramUan': eShramUan,
    'pehchanId': pehchanId,
  };

  factory Weaver.fromJson(Map<String, Object?> j) => Weaver(
    id: _req(j['id']),
    name: _req(j['name']),
    village: _str(j['village']),
    phone: _str(j['phone']),
    eShramUan: _str(j['eShramUan']),
    pehchanId: _str(j['pehchanId']),
  );
}

/// A design the unit pays for at a fixed rate — "Silk saree, 6.2 m, korvai
/// border", paid ₹1,800 a piece.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.unit,
    required this.ratePaise,
    this.yarnGramsPerUnit = 0,
    this.daysPerUnitCenti = 0,
  });

  final String id;
  final String name;
  final PayUnit unit;

  /// Piece rate: paise per piece, or per metre.
  final int ratePaise;

  /// Yarn a unit of this design should consume, in grams. Used to work out
  /// how much issued yarn is still with the weaver. `0` = not tracked.
  final int yarnGramsPerUnit;

  /// Working days one unit takes on the loom, in hundredths of a day (a saree
  /// woven in 4½ days is `450`). Used to compare the piece rate with a daily
  /// minimum wage. `0` = not set.
  final int daysPerUnitCenti;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'unit': unit.name,
    'ratePaise': ratePaise,
    'yarnGramsPerUnit': yarnGramsPerUnit,
    'daysPerUnitCenti': daysPerUnitCenti,
  };

  factory Product.fromJson(Map<String, Object?> j) => Product(
    id: _req(j['id']),
    name: _req(j['name']),
    unit: PayUnit.fromName(j['unit']),
    ratePaise: _int(j['ratePaise']),
    yarnGramsPerUnit: _int(j['yarnGramsPerUnit']),
    daysPerUnitCenti: _int(j['daysPerUnitCenti']),
  );
}

/// One line in the register. Every kind belongs to exactly one weaver.
sealed class Entry {
  const Entry({
    required this.id,
    required this.weaverId,
    required this.date,
    this.note = '',
  });

  final String id;
  final String weaverId;

  /// `yyyy-mm-dd`.
  final String date;
  final String note;

  String get type;

  Map<String, Object?> toJson() => {
    'type': type,
    'id': id,
    'weaverId': weaverId,
    'date': date,
    'note': note,
    ..._fields(),
  };

  Map<String, Object?> _fields();

  static Entry fromJson(Map<String, Object?> j) {
    final id = _req(j['id']);
    final weaverId = _req(j['weaverId']);
    final date = _req(j['date']);
    if (!isIsoDate(date)) throw FormatException('bad date $date');
    final note = _str(j['note']);
    switch (j['type']) {
      case 'yarn':
        return YarnMovement(
          id: id,
          weaverId: weaverId,
          date: date,
          note: note,
          grams: _int(j['grams']),
          yarn: _str(j['yarn']),
          isReturn: j['isReturn'] == true,
        );
      case 'receipt':
        return PieceReceipt(
          id: id,
          weaverId: weaverId,
          date: date,
          note: note,
          productId: _req(j['productId']),
          productName: _str(j['productName']),
          unit: PayUnit.fromName(j['unit']),
          quantityCenti: _int(j['quantityCenti']),
          ratePaise: _int(j['ratePaise']),
          yarnGramsPerUnit: _int(j['yarnGramsPerUnit']),
          daysPerUnitCenti: _int(j['daysPerUnitCenti']),
          deductionPaise: _int(j['deductionPaise']),
        );
      case 'advance':
        return Advance(
          id: id,
          weaverId: weaverId,
          date: date,
          note: note,
          amountPaise: _int(j['amountPaise']),
        );
      case 'payment':
        final ids = j['receiptIds'];
        return Payment(
          id: id,
          weaverId: weaverId,
          date: date,
          note: note,
          slipNo: _int(j['slipNo']),
          receiptIds: ids is List ? ids.map(_req).toList() : const [],
          grossPaise: _int(j['grossPaise']),
          deductionPaise: _int(j['deductionPaise']),
          recoveryPaise: _int(j['recoveryPaise']),
          netPaise: _int(j['netPaise']),
          mode: PaymentMode.fromName(j['mode']),
        );
      default:
        throw FormatException('unknown entry type ${j['type']}');
    }
  }
}

/// Yarn handed to a weaver (or, with [isReturn], handed back unused).
class YarnMovement extends Entry {
  const YarnMovement({
    required super.id,
    required super.weaverId,
    required super.date,
    super.note,
    required this.grams,
    this.yarn = '',
    this.isReturn = false,
  });

  final int grams;

  /// What was issued — "2/120s silk warp", "zari 1 marc". Free text.
  final String yarn;
  final bool isReturn;

  @override
  String get type => 'yarn';

  @override
  Map<String, Object?> _fields() => {
    'grams': grams,
    'yarn': yarn,
    'isReturn': isReturn,
  };
}

/// Finished pieces (or metres) received from a weaver.
///
/// The design's rate, yarn norm and loom days are copied onto the line when
/// it is written, so changing a rate later never rewrites what a weaver was
/// owed for work already handed in.
class PieceReceipt extends Entry {
  const PieceReceipt({
    required super.id,
    required super.weaverId,
    required super.date,
    super.note,
    required this.productId,
    required this.productName,
    required this.unit,
    required this.quantityCenti,
    required this.ratePaise,
    this.yarnGramsPerUnit = 0,
    this.daysPerUnitCenti = 0,
    this.deductionPaise = 0,
  });

  final String productId;
  final String productName;
  final PayUnit unit;
  final int quantityCenti;
  final int ratePaise;
  final int yarnGramsPerUnit;
  final int daysPerUnitCenti;

  /// Money held back for a defect on this lot, with the reason in [note].
  final int deductionPaise;

  /// Rate × quantity, before any deduction.
  int get wagePaise => scaleByCenti(ratePaise, quantityCenti);

  /// What the weaver earned on this line.
  int get earnedPaise => wagePaise - deductionPaise;

  /// Yarn this lot should have used, from the design's norm.
  int get yarnUsedGrams => scaleByCenti(yarnGramsPerUnit, quantityCenti);

  /// Standard loom days for this lot, in hundredths of a day.
  int get standardDaysCenti => scaleByCenti(daysPerUnitCenti, quantityCenti);

  @override
  String get type => 'receipt';

  @override
  Map<String, Object?> _fields() => {
    'productId': productId,
    'productName': productName,
    'unit': unit.name,
    'quantityCenti': quantityCenti,
    'ratePaise': ratePaise,
    'yarnGramsPerUnit': yarnGramsPerUnit,
    'daysPerUnitCenti': daysPerUnitCenti,
    'deductionPaise': deductionPaise,
  };
}

/// Cash given ahead of work, recovered out of later payments.
class Advance extends Entry {
  const Advance({
    required super.id,
    required super.weaverId,
    required super.date,
    super.note,
    required this.amountPaise,
  });

  final int amountPaise;

  @override
  String get type => 'advance';

  @override
  Map<String, Object?> _fields() => {'amountPaise': amountPaise};
}

/// A wage payment: settles the listed receipts, recovers part of the advance,
/// and carries the slip number it was printed under.
class Payment extends Entry {
  const Payment({
    required super.id,
    required super.weaverId,
    required super.date,
    super.note,
    required this.slipNo,
    required this.receiptIds,
    required this.grossPaise,
    required this.deductionPaise,
    required this.recoveryPaise,
    required this.netPaise,
    this.mode = PaymentMode.cash,
  });

  final int slipNo;
  final List<String> receiptIds;
  final int grossPaise;
  final int deductionPaise;
  final int recoveryPaise;
  final int netPaise;
  final PaymentMode mode;

  @override
  String get type => 'payment';

  @override
  Map<String, Object?> _fields() => {
    'slipNo': slipNo,
    'receiptIds': receiptIds,
    'grossPaise': grossPaise,
    'deductionPaise': deductionPaise,
    'recoveryPaise': recoveryPaise,
    'netPaise': netPaise,
    'mode': mode.name,
  };
}

/// Why a change to the register was refused. The message is shown to the
/// user as it is.
class RegisterException implements Exception {
  const RegisterException(this.message);
  final String message;
  @override
  String toString() => message;
}

class Register {
  const Register({
    this.settings = const Settings(),
    this.weavers = const [],
    this.products = const [],
    this.entries = const [],
  });

  static const Register empty = Register();

  /// Bumped when the stored shape changes, so old data can be migrated.
  static const int formatVersion = 1;

  final Settings settings;
  final List<Weaver> weavers;
  final List<Product> products;

  /// Every line, oldest written first.
  final List<Entry> entries;

  Weaver? weaverById(String id) {
    for (final w in weavers) {
      if (w.id == id) return w;
    }
    return null;
  }

  Product? productById(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Entry? entryById(String id) {
    for (final e in entries) {
      if (e.id == id) return e;
    }
    return null;
  }

  List<Entry> entriesFor(String weaverId) =>
      entries.where((e) => e.weaverId == weaverId).toList();

  List<Payment> paymentsFor(String weaverId) => entries
      .whereType<Payment>()
      .where((p) => p.weaverId == weaverId)
      .toList();

  Set<String> get _paidReceiptIds => {
    for (final p in entries.whereType<Payment>()) ...p.receiptIds,
  };

  /// Pieces handed in and not yet paid for, oldest first.
  List<PieceReceipt> unpaidReceipts(String weaverId) {
    final paid = _paidReceiptIds;
    return entries
        .whereType<PieceReceipt>()
        .where((r) => r.weaverId == weaverId && !paid.contains(r.id))
        .toList();
  }

  /// Advances given minus advances recovered through payments.
  int advanceOutstanding(String weaverId) {
    var total = 0;
    for (final e in entries) {
      if (e.weaverId != weaverId) continue;
      if (e is Advance) total += e.amountPaise;
      if (e is Payment) total -= e.recoveryPaise;
    }
    return total;
  }

  /// Yarn issued, less yarn returned, less what the received pieces should
  /// have consumed by their design's norm. Positive = still with the weaver.
  int yarnBalanceGrams(String weaverId) {
    var grams = 0;
    for (final e in entries) {
      if (e.weaverId != weaverId) continue;
      if (e is YarnMovement) grams += e.isReturn ? -e.grams : e.grams;
      if (e is PieceReceipt) grams -= e.yarnUsedGrams;
    }
    return grams;
  }

  /// Total paid out to a weaver, ever.
  int totalPaid(String weaverId) =>
      paymentsFor(weaverId).fold(0, (s, p) => s + p.netPaise);

  /// A line is locked once it is a payment, or a payment to the same weaver
  /// has been written after it. Locked lines are history: they back a slip
  /// someone signed, so they are corrected with a new line, never deleted.
  bool isLocked(Entry entry) {
    if (entry is Payment) return true;
    final at = entries.indexWhere((e) => e.id == entry.id);
    if (at < 0) return false;
    for (var i = at + 1; i < entries.length; i++) {
      final e = entries[i];
      if (e is Payment && e.weaverId == entry.weaverId) return true;
    }
    return false;
  }

  Register copyWith({
    Settings? settings,
    List<Weaver>? weavers,
    List<Product>? products,
    List<Entry>? entries,
  }) => Register(
    settings: settings ?? this.settings,
    weavers: weavers ?? this.weavers,
    products: products ?? this.products,
    entries: entries ?? this.entries,
  );

  /// Adds a weaver, or replaces the one with the same id.
  Register withWeaver(Weaver w) {
    if (w.name.trim().isEmpty) {
      throw const RegisterException('A weaver needs a name.');
    }
    if (w.eShramUan.isNotEmpty &&
        weavers.any((o) => o.id != w.id && o.eShramUan == w.eShramUan)) {
      throw const RegisterException(
        'Another weaver already has this e-Shram UAN.',
      );
    }
    final i = weavers.indexWhere((o) => o.id == w.id);
    final next = [...weavers];
    i < 0 ? next.add(w) : next[i] = w;
    return copyWith(weavers: next);
  }

  /// A weaver with any line in the register cannot be removed: their history
  /// backs slips they have signed.
  Register withoutWeaver(String id) {
    if (entries.any((e) => e.weaverId == id)) {
      throw const RegisterException(
        'This weaver has lines in the register and cannot be removed.',
      );
    }
    return copyWith(weavers: weavers.where((w) => w.id != id).toList());
  }

  Register withProduct(Product p) {
    if (p.name.trim().isEmpty) {
      throw const RegisterException('A design needs a name.');
    }
    if (p.ratePaise <= 0) {
      throw const RegisterException('The piece rate must be more than zero.');
    }
    final i = products.indexWhere((o) => o.id == p.id);
    final next = [...products];
    i < 0 ? next.add(p) : next[i] = p;
    return copyWith(products: next);
  }

  Register withoutProduct(String id) =>
      copyWith(products: products.where((p) => p.id != id).toList());

  /// Appends a line after checking it makes sense on its own.
  Register withEntry(Entry e) {
    if (weaverById(e.weaverId) == null) {
      throw const RegisterException('Unknown weaver.');
    }
    if (!isIsoDate(e.date)) throw const RegisterException('Bad date.');
    switch (e) {
      case YarnMovement(:final grams):
        if (grams <= 0) {
          throw const RegisterException('Yarn weight must be more than zero.');
        }
      case PieceReceipt():
        if (e.quantityCenti <= 0) {
          throw const RegisterException('Quantity must be more than zero.');
        }
        if (e.unit == PayUnit.piece && e.quantityCenti % 100 != 0) {
          throw const RegisterException('Pieces are counted whole.');
        }
        if (e.deductionPaise < 0 || e.deductionPaise > e.wagePaise) {
          throw const RegisterException(
            'A deduction cannot be more than the wage for the lot.',
          );
        }
      case Advance(:final amountPaise):
        if (amountPaise <= 0) {
          throw const RegisterException('An advance must be more than zero.');
        }
      case Payment():
      // Payments are built by settle() in wages.dart, which checks them.
    }
    return copyWith(entries: [...entries, e]);
  }

  Register withoutEntry(String id) {
    final e = entryById(id);
    if (e == null) return this;
    if (isLocked(e)) {
      throw const RegisterException(
        'This line is covered by a payment slip and cannot be deleted.',
      );
    }
    return copyWith(entries: entries.where((x) => x.id != id).toList());
  }

  Map<String, Object?> toJson() => {
    'format': formatVersion,
    'settings': settings.toJson(),
    'weavers': [for (final w in weavers) w.toJson()],
    'products': [for (final p in products) p.toJson()],
    'entries': [for (final e in entries) e.toJson()],
  };

  /// Reads a stored register. Throws [FormatException] on any shape it does
  /// not recognise, so the caller can refuse it rather than half-load it.
  factory Register.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('register is not an object');
    }
    List<Map<String, Object?>> list(String key) {
      final v = json[key];
      if (v == null) return const [];
      if (v is! List) throw FormatException('$key is not a list');
      return [
        for (final item in v)
          if (item is Map<String, Object?>)
            item
          else
            throw FormatException('$key holds a non-object'),
      ];
    }

    final s = json['settings'];
    return Register(
      settings: s is Map<String, Object?>
          ? Settings.fromJson(s)
          : const Settings(),
      weavers: list('weavers').map(Weaver.fromJson).toList(),
      products: list('products').map(Product.fromJson).toList(),
      entries: list('entries').map(Entry.fromJson).toList(),
    );
  }
}

String _str(Object? v) => v is String ? v : '';

String _req(Object? v) {
  if (v is String && v.isNotEmpty) return v;
  throw FormatException('missing text field ($v)');
}

int _int(Object? v, {int fallback = 0}) {
  if (v is int) return v;
  if (v == null) return fallback;
  throw FormatException('not an integer: $v');
}
