part of 'formula_evaluator.dart';

double? _evalFormulaBuiltin(
  String name,
  List<double> pos,
  Map<String, double> kw,
) {
  double arg(int index, String key, double fallback) {
    if (kw.containsKey(key)) return kw[key]!;
    if (index < pos.length) return pos[index];
    return fallback;
  }

  switch (name) {
    case 'min':
      if (pos.isEmpty) return null;
      return pos.reduce(math.min);
    case 'max':
      if (pos.isEmpty) return null;
      return pos.reduce(math.max);
    case 'abs':
      return pos.isEmpty ? null : pos.first.abs();
    case 'round':
      return pos.isEmpty ? null : pos.first.roundToDouble();
    case 'floor':
      return pos.isEmpty ? null : pos.first.floorToDouble();
    case 'ceil':
      return pos.isEmpty ? null : pos.first.ceilToDouble();

    case 'calc_discount':
      if (pos.isEmpty && !kw.containsKey('subtotal')) return null;
      return _calcFormulaDiscount(
        subtotal: arg(0, 'subtotal', 0),
        discountPct: arg(1, 'discount_pct', 0),
        discountAmt: arg(2, 'discount_amt', 0),
        discountMax: arg(3, 'discount_max', 0),
      );

    case 'calc_vat_total':
      if (pos.isEmpty && !kw.containsKey('pre_tax')) return null;
      final double preTax = arg(0, 'pre_tax', 0);
      final double vatRate = arg(1, 'vat_rate', 10);
      return (preTax * (1.0 + vatRate / 100.0)).roundToDouble();

    case 'calc_item_detail_total':
      if (pos.isEmpty && !kw.containsKey('unit_price')) return null;
      final double unitPrice = arg(0, 'unit_price', 0);
      final double qty = arg(1, 'qty', 1);
      final double discountAmt = arg(2, 'discount_amt', 0);
      final double discountPct = arg(3, 'discount_pct', 0);
      final double vatRate = arg(4, 'vat_rate', 10);
      final double sub = unitPrice * qty;
      final double disc = _calcFormulaDiscount(
        subtotal: sub,
        discountPct: discountPct,
        discountAmt: discountAmt,
      );
      return ((sub - disc) * (1.0 + vatRate / 100.0)).roundToDouble();

    case 'calc_fnb_total':
      if (pos.isEmpty && !kw.containsKey('subtotal')) return null;
      final double subtotal = arg(0, 'subtotal', 0);
      final double disc = _calcFormulaDiscount(
        subtotal: subtotal,
        discountPct: arg(1, 'discount_pct', 0),
        discountAmt: arg(2, 'discount_amt', 0),
        discountMax: arg(3, 'discount_max', 0),
      );
      final double surcharge = arg(4, 'surcharge', 0);
      final double vatRate = arg(5, 'vat_rate', 10);
      return (((subtotal - disc) + surcharge) * (1.0 + vatRate / 100.0))
          .roundToDouble();

    case 'calc_retail_total':
      if (pos.isEmpty && !kw.containsKey('subtotal')) return null;
      final double subtotal = arg(0, 'subtotal', 0);
      final double disc = _calcFormulaDiscount(
        subtotal: subtotal,
        discountPct: arg(1, 'discount_pct', 0),
        discountAmt: arg(2, 'discount_amt', 0),
      );
      final double vatRate = arg(3, 'vat_rate', 10);
      final double includeVat = arg(4, 'price_include_vat', 0);
      final double taxable = subtotal - disc;
      if (includeVat > 0) return taxable.roundToDouble();
      return (taxable * (1.0 + vatRate / 100.0)).roundToDouble();

    case 'calc_change':
      final double cashGiven = arg(0, 'cash_given', 0);
      final double total = arg(1, 'total', 0);
      return math.max(0.0, cashGiven - total);

    case 'calc_debt':
      final double total = arg(0, 'total', 0);
      final double paid = arg(1, 'paid_amount', 0);
      return math.max(0.0, (total - paid).roundToDouble());

    case 'calc_gold_line_total':
      final double unitPrice = arg(0, 'unit_price', 0);
      final double qty = arg(1, 'qty', 1);
      final double piecework = arg(2, 'piecework', 0);
      final double d1 = arg(3, 'd1', 0);
      final double d2 = arg(4, 'd2', 0);
      final double discountPct = arg(5, 'discount_pct', 0);
      final double discountAmt = arg(6, 'discount_amt', 0);
      final bool clamp = arg(7, 'clamp_discount', 1) > 0;
      final double base = unitPrice * qty;
      final double wage = piecework + d1 + d2;
      double disc = 0;
      if (discountAmt > 0) {
        disc = clamp ? math.min(discountAmt, base) : discountAmt;
      } else if (discountPct > 0) {
        disc = (base * discountPct / 100.0).roundToDouble();
        if (clamp) disc = math.min(disc, base);
      }
      final double netBase = clamp ? math.max(0.0, base - disc) : (base - disc);
      return (netBase + wage).roundToDouble();

    case 'calc_gold_tax_reduction':
      final double preTax = arg(0, 'pre_tax', 0);
      final double taxRate = arg(1, 'tax_rate', 3);
      final double reductionPct = arg(2, 'reduction_pct', 20);
      if (preTax <= 0 || taxRate <= 0 || reductionPct <= 0) return 0.0;
      return (preTax * (taxRate / 100.0) * (reductionPct / 100.0))
          .roundToDouble();

    case 'calc_gold_order_total':
      final double subtotal = arg(0, 'subtotal', 0);
      final double disc = _calcFormulaDiscount(
        subtotal: subtotal,
        discountPct: arg(1, 'discount_pct', 0),
        discountAmt: arg(2, 'discount_amt', 0),
      );
      final double surcharge = arg(3, 'surcharge', 0);
      final double vatRate = arg(4, 'vat_rate', 0);
      final double taxRedRate = arg(5, 'tax_reduction_rate', 0);
      final double taxRedPct = arg(6, 'tax_reduction_pct', 20);
      final double preTax = math.max(0.0, subtotal - disc) + surcharge;
      final double vatAmt =
          vatRate > 0 ? (preTax * vatRate / 100.0).roundToDouble() : 0.0;
      final double taxRed = (taxRedRate > 0 && preTax > 0 && taxRedPct > 0)
          ? (preTax * (taxRedRate / 100.0) * (taxRedPct / 100.0))
              .roundToDouble()
          : 0.0;
      return math.max(0.0, (preTax + vatAmt - taxRed).roundToDouble());

    default:
      return null;
  }
}

double _calcFormulaDiscount({
  required double subtotal,
  double discountPct = 0,
  double discountAmt = 0,
  double discountMax = 0,
}) {
  double disc = 0;
  if (discountAmt > 0) {
    disc = discountAmt;
  } else if (discountPct > 0) {
    disc = (subtotal * discountPct / 100.0).roundToDouble();
    if (discountMax > 0) {
      disc = math.min(disc, discountMax);
    }
  }
  return math.min(disc, subtotal);
}
