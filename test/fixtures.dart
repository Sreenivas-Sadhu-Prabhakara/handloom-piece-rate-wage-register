import 'package:handloom_wage_register/domain/register.dart';

/// The worked example used across the tests and on the explainer page.
const lakshmi = Weaver(
  id: 'w1',
  name: 'Lakshmi',
  village: 'Pochampally',
  eShramUan: '123456789012',
  pehchanId: 'PH-2023-0042',
);

const saree = Product(
  id: 'p1',
  name: 'Silk saree',
  unit: PayUnit.piece,
  ratePaise: 180000, // ₹1,800 a piece
  yarnGramsPerUnit: 450,
  daysPerUnitCenti: 450, // 4.5 loom days
);

const cotton = Product(
  id: 'p2',
  name: 'Cotton fabric',
  unit: PayUnit.metre,
  ratePaise: 4550, // ₹45.50 a metre
  yarnGramsPerUnit: 80,
  daysPerUnitCenti: 25, // a quarter day a metre
);

PieceReceipt receiptOf(
  Product p,
  int quantityCenti, {
  String id = 'rc',
  String weaverId = 'w1',
  String date = '2026-12-02',
  int deductionPaise = 0,
  String note = '',
}) => PieceReceipt(
  id: id,
  weaverId: weaverId,
  date: date,
  productId: p.id,
  productName: p.name,
  unit: p.unit,
  quantityCenti: quantityCenti,
  ratePaise: p.ratePaise,
  yarnGramsPerUnit: p.yarnGramsPerUnit,
  daysPerUnitCenti: p.daysPerUnitCenti,
  deductionPaise: deductionPaise,
  note: note,
);

/// Lakshmi: 2 kg yarn out, ₹3,000 advance, 2 sarees (₹100 held back for a
/// weft float) and 12.25 m of cotton handed in.
Register workedExample() => const Register()
    .copyWith(settings: const Settings(unitName: 'Sri Handlooms'))
    .withWeaver(lakshmi)
    .withProduct(saree)
    .withProduct(cotton)
    .withEntry(
      const YarnMovement(
        id: 'y1',
        weaverId: 'w1',
        date: '2026-12-01',
        grams: 2000,
        yarn: 'silk warp',
      ),
    )
    .withEntry(
      const Advance(
        id: 'a1',
        weaverId: 'w1',
        date: '2026-12-01',
        amountPaise: 300000,
      ),
    )
    .withEntry(
      receiptOf(
        saree,
        200,
        id: 'rc1',
        deductionPaise: 10000,
        note: 'weft float',
      ),
    )
    .withEntry(receiptOf(cotton, 1225, id: 'rc2', date: '2026-12-05'));
