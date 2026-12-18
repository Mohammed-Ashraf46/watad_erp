import 'package:flutter/foundation.dart';

/// Lifecycle status of a promotional magazine/flyer campaign.
enum PromotionStatus {
  draft('مسودة'),
  scheduled('مجدول'),
  active('نشط الآن'),
  paused('موقوف مؤقتاً'),
  expired('منتهي');

  const PromotionStatus(this.labelAr);
  final String labelAr;
}

/// Single product line included inside a [PromotionCampaign].
@immutable
class PromotionItem {
  const PromotionItem({
    required this.id,
    required this.productId,
    required this.productCode,
    required this.productName,
    this.barcode,
    required this.unitName,
    required this.regularPrice,
    required this.costPrice,
    required this.promoPrice,
    this.minQty = 0.0,
    this.maxQty = 0.0,
  });

  final String id;
  final String productId;
  final String productCode;
  final String productName;
  final String? barcode;
  final String unitName;
  final double regularPrice;
  final double costPrice;
  final double promoPrice;
  final double minQty;
  final double maxQty;

  /// Monetary savings per unit (`regularPrice - promoPrice`).
  double get discountAmount => regularPrice - promoPrice;

  /// Percentage discount relative to [regularPrice].
  double get discountPercent =>
      regularPrice <= 0 ? 0.0 : ((regularPrice - promoPrice) / regularPrice) * 100.0;

  /// Unit profit under promotional price (`promoPrice - costPrice`).
  double get profitAmount => promoPrice - costPrice;

  /// Profit margin % relative to [promoPrice].
  double get profitMarginPercent =>
      promoPrice <= 0 ? 0.0 : ((promoPrice - costPrice) / promoPrice) * 100.0;

  /// True when promo price fails to discount below regular selling price.
  bool get isPriceNotDiscounted =>
      regularPrice > 0 && promoPrice >= regularPrice - 0.001;

  /// True when promo price drops strictly below the product's cost price.
  bool get isBelowCost => promoPrice < costPrice - 0.001;

  /// True when promo price yields non-negative margin under 5%.
  bool get isLowMargin =>
      !isBelowCost && profitMarginPercent >= 0.0 && profitMarginPercent < 5.0;

  PromotionItem copyWith({
    String? id,
    String? productId,
    String? productCode,
    String? productName,
    String? barcode,
    bool clearBarcode = false,
    String? unitName,
    double? regularPrice,
    double? costPrice,
    double? promoPrice,
    double? minQty,
    double? maxQty,
  }) {
    return PromotionItem(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productCode: productCode ?? this.productCode,
      productName: productName ?? this.productName,
      barcode: clearBarcode ? null : (barcode ?? this.barcode),
      unitName: unitName ?? this.unitName,
      regularPrice: regularPrice ?? this.regularPrice,
      costPrice: costPrice ?? this.costPrice,
      promoPrice: promoPrice ?? this.promoPrice,
      minQty: minQty ?? this.minQty,
      maxQty: maxQty ?? this.maxQty,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'productId': productId,
        'productCode': productCode,
        'productName': productName,
        'barcode': barcode,
        'unitName': unitName,
        'regularPrice': regularPrice,
        'costPrice': costPrice,
        'promoPrice': promoPrice,
        'minQty': minQty,
        'maxQty': maxQty,
      };

  factory PromotionItem.fromJson(Map<String, dynamic> json) => PromotionItem(
        id: json['id'] as String,
        productId: json['productId'] as String,
        productCode: json['productCode'] as String,
        productName: json['productName'] as String,
        barcode: json['barcode'] as String?,
        unitName: json['unitName'] as String,
        regularPrice: (json['regularPrice'] as num).toDouble(),
        costPrice: (json['costPrice'] as num).toDouble(),
        promoPrice: (json['promoPrice'] as num).toDouble(),
        minQty: (json['minQty'] as num?)?.toDouble() ?? 0.0,
        maxQty: (json['maxQty'] as num?)?.toDouble() ?? 0.0,
      );
}

/// Promotional magazine/flyer campaign containing discounted items and dates.
@immutable
class PromotionCampaign {
  const PromotionCampaign({
    required this.id,
    required this.code,
    required this.name,
    this.notes = '',
    required this.startDate,
    required this.endDate,
    this.isDraft = false,
    this.isEnabled = true,
    this.priority = 0,
    this.items = const [],
    required this.createdAt,
    required this.updatedAt,
    required this.createdBy,
  });

  final String id;
  final String code;
  final String name;
  final String notes;
  final DateTime startDate;
  final DateTime endDate;
  final bool isDraft;
  final bool isEnabled;
  final int priority;
  final List<PromotionItem> items;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;

  /// Resolves the operational campaign status at [now].
  PromotionStatus statusAt(DateTime now) {
    if (isDraft) return PromotionStatus.draft;
    if (now.isAfter(endDate)) return PromotionStatus.expired;
    if (!isEnabled) return PromotionStatus.paused;
    if (now.isBefore(startDate)) return PromotionStatus.scheduled;
    return PromotionStatus.active;
  }

  /// Count of items priced strictly below cost price.
  int get belowCostCount => items.where((i) => i.isBelowCost).length;

  /// Count of items whose promo price is zero or not below regular selling price.
  int get notDiscountedCount =>
      items.where((i) => i.promoPrice <= 0 || i.isPriceNotDiscounted).length;

  /// Average discount percentage across all items in the campaign.
  double get averageDiscountPercent {
    if (items.isEmpty) return 0.0;
    final sum = items.fold<double>(0.0, (s, i) => s + i.discountPercent);
    return sum / items.length;
  }

  PromotionCampaign copyWith({
    String? id,
    String? code,
    String? name,
    String? notes,
    DateTime? startDate,
    DateTime? endDate,
    bool? isDraft,
    bool? isEnabled,
    int? priority,
    List<PromotionItem>? items,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
  }) {
    return PromotionCampaign(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      notes: notes ?? this.notes,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isDraft: isDraft ?? this.isDraft,
      isEnabled: isEnabled ?? this.isEnabled,
      priority: priority ?? this.priority,
      items: items ?? this.items,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'notes': notes,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'isDraft': isDraft,
        'isEnabled': isEnabled,
        'priority': priority,
        'items': [for (final item in items) item.toJson()],
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'createdBy': createdBy,
      };

  factory PromotionCampaign.fromJson(Map<String, dynamic> json) =>
      PromotionCampaign(
        id: json['id'] as String,
        code: json['code'] as String,
        name: json['name'] as String,
        notes: json['notes'] as String? ?? '',
        startDate: DateTime.parse(json['startDate'] as String),
        endDate: DateTime.parse(json['endDate'] as String),
        isDraft: json['isDraft'] as bool? ?? false,
        isEnabled: json['isEnabled'] as bool? ?? true,
        priority: json['priority'] as int? ?? 0,
        items: [
          for (final raw in (json['items'] as List<dynamic>? ?? const []))
            PromotionItem.fromJson(raw as Map<String, dynamic>),
        ],
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        createdBy: json['createdBy'] as String,
      );
}

/// Winning active promotional offer resolved for a specific product.
@immutable
class ActiveProductOffer {
  const ActiveProductOffer({
    required this.campaignId,
    required this.campaignCode,
    required this.campaignName,
    required this.itemId,
    required this.productId,
    required this.promoPrice,
    required this.regularPrice,
    required this.costPrice,
    required this.minQty,
    required this.maxQty,
    required this.startDate,
    required this.endDate,
    DateTime? farthestActiveEndDate,
    this.activeCampaignCount = 1,
    this.activeCampaignSummaries = const [],
    required this.priority,
    required this.campaignUpdatedAt,
  }) : farthestActiveEndDate = farthestActiveEndDate ?? endDate;

  final String campaignId;
  final String campaignCode;
  final String campaignName;
  final String itemId;
  final String productId;
  final double promoPrice;
  final double regularPrice;
  final double costPrice;
  final double minQty;
  final double maxQty;
  final DateTime startDate;
  final DateTime endDate;

  /// Latest [endDate] across ALL currently active campaigns containing [productId].
  final DateTime farthestActiveEndDate;

  /// Number of simultaneous currently active campaigns containing [productId].
  final int activeCampaignCount;

  /// Human-readable summaries of overlapping active magazines (`name (حتى YYYY-MM-DD)`).
  final List<String> activeCampaignSummaries;

  final int priority;
  final DateTime campaignUpdatedAt;

  ActiveProductOffer copyWith({
    DateTime? farthestActiveEndDate,
    int? activeCampaignCount,
    List<String>? activeCampaignSummaries,
  }) {
    return ActiveProductOffer(
      campaignId: campaignId,
      campaignCode: campaignCode,
      campaignName: campaignName,
      itemId: itemId,
      productId: productId,
      promoPrice: promoPrice,
      regularPrice: regularPrice,
      costPrice: costPrice,
      minQty: minQty,
      maxQty: maxQty,
      startDate: startDate,
      endDate: endDate,
      farthestActiveEndDate:
          farthestActiveEndDate ?? this.farthestActiveEndDate,
      activeCampaignCount: activeCampaignCount ?? this.activeCampaignCount,
      activeCampaignSummaries:
          activeCampaignSummaries ?? this.activeCampaignSummaries,
      priority: priority,
      campaignUpdatedAt: campaignUpdatedAt,
    );
  }

  double get discountAmount => regularPrice - promoPrice;
  double get discountPercent =>
      regularPrice <= 0 ? 0.0 : ((regularPrice - promoPrice) / regularPrice) * 100.0;
  bool get isBelowCost => promoPrice < costPrice - 0.001;
}

/// Pure result of evaluating a POS cart line against an [ActiveProductOffer].
@immutable
class PosPromoLineEvaluation {
  const PosPromoLineEvaluation({
    required this.effectiveLineTotal,
    required this.effectiveUnitPrice,
    required this.promoQtyApplied,
    required this.regularQtyApplied,
    required this.totalSavings,
    required this.isPromoApplied,
    this.missingQtyForPromo = 0.0,
    this.campaignId,
    this.campaignCode,
    this.campaignName,
    this.promoUnitPrice,
    this.regularUnitPrice,
  });

  final double effectiveLineTotal;
  final double effectiveUnitPrice;
  final double promoQtyApplied;
  final double regularQtyApplied;
  final double totalSavings;
  final bool isPromoApplied;
  final double missingQtyForPromo;
  final String? campaignId;
  final String? campaignCode;
  final String? campaignName;
  final double? promoUnitPrice;
  final double? regularUnitPrice;

  bool get isSplitPricing =>
      isPromoApplied && promoQtyApplied > 0 && regularQtyApplied > 0;
}
