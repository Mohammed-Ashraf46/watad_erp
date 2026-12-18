import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/promotion_models.dart';

/// Conflict details returned when a product appears in multiple overlapping
/// non-draft enabled campaigns.
@immutable
class OverlappingPromotionConflict {
  const OverlappingPromotionConflict({
    required this.productId,
    required this.conflictingCampaignId,
    required this.conflictingCampaignCode,
    required this.conflictingCampaignName,
    required this.conflictingPromoPrice,
  });

  final String productId;
  final String conflictingCampaignId;
  final String conflictingCampaignCode;
  final String conflictingCampaignName;
  final double conflictingPromoPrice;
}

/// Pure promotional resolution, overlap detection, and POS line pricing engine.
abstract final class PromotionPricingEngine {
  static String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Resolves a map of currently active offers keyed by `productId`.
  ///
  /// Conflict resolution rule when a product exists in multiple simultaneous
  /// active campaigns:
  /// 1. Lowest `promoPrice` wins.
  /// 2. Higher campaign `priority` breaks ties.
  /// 3. Newer `updatedAt` breaks remaining ties.
  ///
  /// Simultaneously tracks the **farthest (maximum) `endDate`** across ALL
  /// active campaigns containing that product into `farthestActiveEndDate`,
  /// along with `activeCampaignCount` and `activeCampaignSummaries`.
  static Map<String, ActiveProductOffer> resolveActiveOffersMap(
    List<PromotionCampaign> campaigns, {
    DateTime? now,
  }) {
    final evalNow = now ?? DateTime.now();
    final winners = <String, ActiveProductOffer>{};
    final farthestByProduct = <String, DateTime>{};
    final summariesByProduct = <String, List<String>>{};

    for (final campaign in campaigns) {
      if (campaign.statusAt(evalNow) != PromotionStatus.active) continue;

      final summary = '${campaign.name} (حتى ${_fmtDate(campaign.endDate)})';
      for (final item in campaign.items) {
        final pid = item.productId;
        final prevFarthest = farthestByProduct[pid];
        if (prevFarthest == null || campaign.endDate.isAfter(prevFarthest)) {
          farthestByProduct[pid] = campaign.endDate;
        }
        summariesByProduct.putIfAbsent(pid, () => []).add(summary);

        final candidate = ActiveProductOffer(
          campaignId: campaign.id,
          campaignCode: campaign.code,
          campaignName: campaign.name,
          itemId: item.id,
          productId: pid,
          promoPrice: item.promoPrice,
          regularPrice: item.regularPrice,
          costPrice: item.costPrice,
          minQty: item.minQty,
          maxQty: item.maxQty,
          startDate: campaign.startDate,
          endDate: campaign.endDate,
          priority: campaign.priority,
          campaignUpdatedAt: campaign.updatedAt,
        );

        final existing = winners[pid];
        if (existing == null || _shouldCandidateReplace(candidate, existing)) {
          winners[pid] = candidate;
        }
      }
    }

    return {
      for (final entry in winners.entries)
        entry.key: entry.value.copyWith(
          farthestActiveEndDate: farthestByProduct[entry.key],
          activeCampaignCount: summariesByProduct[entry.key]?.length ?? 1,
          activeCampaignSummaries: List.unmodifiable(
            summariesByProduct[entry.key] ?? const [],
          ),
        ),
    };
  }

  static bool _shouldCandidateReplace(
    ActiveProductOffer candidate,
    ActiveProductOffer existing,
  ) {
    final priceDiff = candidate.promoPrice - existing.promoPrice;
    if (priceDiff.abs() > 0.0001) {
      return priceDiff < 0; // Lowest promo price wins
    }
    if (candidate.priority != existing.priority) {
      return candidate.priority > existing.priority; // Higher priority wins
    }
    return candidate.campaignUpdatedAt.isAfter(existing.campaignUpdatedAt);
  }

  /// Detects products in [current] that also appear in other enabled non-draft
  /// campaigns whose date ranges overlap with `[current.startDate, current.endDate]`.
  static Map<String, List<OverlappingPromotionConflict>>
      detectOverlappingProducts(
    PromotionCampaign current,
    List<PromotionCampaign> allCampaigns,
  ) {
    final conflicts = <String, List<OverlappingPromotionConflict>>{};
    final currentProductIds = {for (final i in current.items) i.productId};
    if (currentProductIds.isEmpty) return conflicts;

    for (final other in allCampaigns) {
      if (other.id == current.id) continue;
      if (other.isDraft || !other.isEnabled) continue;

      final rangesOverlap = !current.endDate.isBefore(other.startDate) &&
          !other.endDate.isBefore(current.startDate);
      if (!rangesOverlap) continue;

      for (final item in other.items) {
        if (!currentProductIds.contains(item.productId)) continue;
        conflicts.putIfAbsent(item.productId, () => []).add(
              OverlappingPromotionConflict(
                productId: item.productId,
                conflictingCampaignId: other.id,
                conflictingCampaignCode: other.code,
                conflictingCampaignName: other.name,
                conflictingPromoPrice: item.promoPrice,
              ),
            );
      }
    }

    return conflicts;
  }

  /// Evaluates effective POS cart line pricing for [quantity] given [regularUnitPrice]
  /// and an optional [offer] (handling `minQty` minimum threshold and `maxQty`
  /// promotional quantity cap split pricing).
  static PosPromoLineEvaluation evaluateCartLinePricing({
    required double regularUnitPrice,
    required double quantity,
    ActiveProductOffer? offer,
  }) {
    final safeQty = math.max(0.0, quantity);
    final safeRegular = math.max(0.0, regularUnitPrice);

    if (offer == null || safeQty <= 0) {
      final lineTotal = safeQty * safeRegular;
      return PosPromoLineEvaluation(
        effectiveLineTotal: lineTotal,
        effectiveUnitPrice: safeRegular,
        promoQtyApplied: 0.0,
        regularQtyApplied: safeQty,
        totalSavings: 0.0,
        isPromoApplied: false,
        regularUnitPrice: safeRegular,
      );
    }

    final safePromo = math.max(0.0, offer.promoPrice);
    // Do not apply promo if promo price isn't actually lower than regular price
    if (safePromo >= safeRegular - 0.0001) {
      final lineTotal = safeQty * safeRegular;
      return PosPromoLineEvaluation(
        effectiveLineTotal: lineTotal,
        effectiveUnitPrice: safeRegular,
        promoQtyApplied: 0.0,
        regularQtyApplied: safeQty,
        totalSavings: 0.0,
        isPromoApplied: false,
        regularUnitPrice: safeRegular,
      );
    }

    // Check minimum quantity threshold
    if (offer.minQty > 0 && safeQty + 0.0001 < offer.minQty) {
      final lineTotal = safeQty * safeRegular;
      return PosPromoLineEvaluation(
        effectiveLineTotal: lineTotal,
        effectiveUnitPrice: safeRegular,
        promoQtyApplied: 0.0,
        regularQtyApplied: safeQty,
        totalSavings: 0.0,
        isPromoApplied: false,
        missingQtyForPromo: math.max(0.0, offer.minQty - safeQty),
        campaignId: offer.campaignId,
        campaignCode: offer.campaignCode,
        campaignName: offer.campaignName,
        promoUnitPrice: safePromo,
        regularUnitPrice: safeRegular,
      );
    }

    final double promoQty;
    final double regularQty;
    if (offer.maxQty <= 0 || safeQty <= offer.maxQty + 0.0001) {
      promoQty = safeQty;
      regularQty = 0.0;
    } else {
      promoQty = offer.maxQty;
      regularQty = math.max(0.0, safeQty - offer.maxQty);
    }

    final lineTotal = (promoQty * safePromo) + (regularQty * safeRegular);
    final regularTotal = safeQty * safeRegular;
    final savings = math.max(0.0, regularTotal - lineTotal);
    final effectiveUnit = safeQty <= 0 ? safeRegular : lineTotal / safeQty;

    return PosPromoLineEvaluation(
      effectiveLineTotal: lineTotal,
      effectiveUnitPrice: effectiveUnit,
      promoQtyApplied: promoQty,
      regularQtyApplied: regularQty,
      totalSavings: savings,
      isPromoApplied: promoQty > 0,
      campaignId: offer.campaignId,
      campaignCode: offer.campaignCode,
      campaignName: offer.campaignName,
      promoUnitPrice: safePromo,
      regularUnitPrice: safeRegular,
    );
  }
}
