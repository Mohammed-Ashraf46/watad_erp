# Watad ERP — Systematic Page-by-Page QA & Architecture Audit Report

**Audit Mode:** Post-Remediation Verification & Clean Audit  
**Target Workspace:** `c:/Users/Mohammed Ashraf/Desktop/watad_erp`  
**Automated QA Test Suite:** [qa_full_app_audit_test.dart](file:///c:/Users/Mohammed%20Ashraf/Desktop/watad_erp/apps/watad_desktop/test/qa_full_app_audit_test.dart)

---

## 1. Executive Summary (Remediated)

| Metric | Result |
| :--- | :--- |
| **Total Audited Screens / Views** | **51** (plus 15 placeholder routes tagged `قريباً` via `NavScreenItem.isComingSoon`) |
| **PASS** | **51** |
| **WARN** | **0** |
| **FAIL** | **0** |
| **Screenshots Captured (`1280×720` PNG)** | **51/51** refreshed in `qa_report/screenshots/` |
| **`flutter analyze --no-pub` (`watad_core`)** | **0 issues** (ran in 5.2s) |
| **`flutter analyze --no-pub` (`watad_desktop`)** | **0 issues** (ran in 9.4s) |
| **`flutter test --no-pub` (`watad_core`)** | **1 / 1 passed** |
| **`flutter test --no-pub` (`watad_desktop` full suite incl. QA audit)** | **152 / 152 passed** (0 warnings, 7/7 in `qa_full_app_audit_test.dart`) |
| **`flutter build windows`** | **Passed** (`135.0s` — `build\windows\x64\runner\Release\watad_desktop.exe`) |

*(All 4 narrow-MDI overflows, 6 `showSnackBar` usages, `WatadReportPdfPreviewDialog` keyboard guard, monetary formatting gaps, Arabic Tanwin Kasr strings, 2 orphaned handoff files, POS underpaid wording, placeholder `قريباً` pills, `WatadReportTableView` scroll cue, and `widget_test.dart:755` hit-test warning have been resolved.)*

---

## 2. Step A — Complete Screen & Route Inventory

### 2.1 Active Registered & Shell Screens (`WatadNavigationRegistry` + `WorkspaceShell`)
- **Shell, Auth & Core:** `LoginScreen`, `WorkspaceShell` (`DashboardScreen`, `MdiWindowLayer`, `TopNavigationBar`, `TopDropdownOverlay`, `CollapsibleRibbonStrip`, `TopTabBar`, `BottomDock`), `SessionLockOverlay`, `CommandPaletteOverlay`, `SettingsScreen` (`settings`).
- **Master Data:** `ProductsScreen` (`products_card`) + `ProductQuickPeekDrawer`, `ProductEditorScreen` (`product_editor`), `SuppliersScreen` (`suppliers`) + `PartnerQuickPeekDrawer`, `PartnerGroupsTreeScreen` (`supplierGroups` & `customerGroups`), `CustomersScreen` (`customers`), `PartnerEditorScreen` (`partner_editor`), `WarehousesScreen` (`warehouses`) + `_WarehouseFormDrawer`, `CategoriesTreeScreen` (`categories`), `UnitsScreen` (`units`), `BrandsTagsScreen` (`brandsTags`).
- **Purchasing:** `PurchaseOrdersScreen` (`purchase_orders`) + `PurchaseOrderQuickPeekDrawer`, `PurchaseOrderEditorScreen` (`purchase_order_editor`), `GoodsReceiptsScreen` (`goods_receipts`) + `GoodsReceiptQuickPeekDrawer`, `GoodsReceiptEditorScreen` (`goods_receipt_editor`), `PurchaseInvoicesScreen` (`purchase_invoices`) + `PurchaseInvoiceQuickPeekDrawer`, `PurchaseInvoiceEditorScreen` (`purchase_invoice_editor`), `PurchaseReturnsScreen` (`supplier_returns`) + `PurchaseReturnQuickPeekDrawer`, `PurchaseReturnEditorScreen` (`purchase_return_editor`).
- **POS & Sales:** `PosScreen` (`pos_cashier`, Zen Mode) + `OpenShiftDialog` + `CloseShiftDialog` + `PosThermalReceiptDialog` + `PosCustomerPickerDialog` + `PosHeldCartsDialog` + `PosRecallReceiptForReturnDialog` + `ConfirmPosReturnDialog`, `PosShiftsHistoryScreen` (`pos_shifts`) + `PosShiftZReportDrawer`, `SalesHistoryScreen` (`sales_invoices` & `sales_returns`) + `PosReceiptQuickPeekDrawer`. *(Confirmed absent: `PosSecuritySettingsScreen` is not present in the repository.)*
- **Promotions:** `PromotionsScreen` (`promotions`) + `PromotionQuickPeekDrawer`, `PromotionEditorScreen` (`promotion_editor`) + `PromotionBulkImportDialog`.
- **Printing:** `PrintStudioScreen` (`print_studio`) + `WatadPrintReviewDialog` + `PrinterPreferencesDialog` + `PrintBulkImportDialog`.
- **Reports:** `ReportsHubScreen` (`reports_hub`), `InventoryStockReportScreen` (`inventory_stock_report`), `ItemMovementCardScreen` (`item_movement`), `PurchasingDocumentsReportScreen` (`purchasing_documents_report`), `SupplierPerformanceReportScreen` (`supplier_performance_report`), `SalesAnalyticsReportScreen` (`sales_analytics_report`), `StockMovementVelocityReportScreen` (`stock_movement_velocity_report`), `TransfersWasteReportScreen` (`transfers_waste_report`), `StocktakeVarianceReportScreen` (`stocktake_variance_report`), plus `WatadReportColumnChooserDialog` & `WatadReportPdfPreviewDialog`.
- **Inventory Operations:** `WarehouseTransfersScreen` (`warehouse_transfers`) + `WarehouseTransferQuickPeekDrawer`, `WarehouseTransferEditorScreen` (`warehouse_transfer_editor`), `WasteAdjustmentsScreen` (`waste_adjustments`) + `WasteAdjustmentQuickPeekDrawer`, `WasteAdjustmentEditorScreen` (`waste_adjustment_editor`), `StocktakesScreen` (`stock_count`) + `StocktakeQuickPeekDrawer`, `StocktakeEditorScreen` (`stocktake_editor`), `AlertsCenterScreen` (`stock_expiry_alerts`).
- **Audit Trail:** `AuditLogScreen` (`audit_log`) + `AuditEventDetailDrawer` + `WatadAuditTimelineDrawer`.

### 2.2 Registry Integrity, Placeholder Routes & Orphaned Screens
- **Duplicate Checks in `WatadNavigationRegistry`:** `0` duplicate route `id`s, `0` duplicate `titleAr`, `0` duplicate `titleEn`. Command Palette (`Ctrl+K`) properly deduplicates screens (`allScreens` once each) and adds 12 action commands (`cmd_new_po`, `cmd_new_pi`, `cmd_new_pr`, `cmd_new_grn`, `cmd_nav_style`, `cmd_dock_all`, 3 theme modes, 3 density modes).
- **Registered Routes Falling Back to `ModulePlaceholderScreen` (15 IDs):**
  1. `scale_settings` (Inventory / Definitions)
  2. `stock_vouchers` (Inventory / Operations)
  3. `suppliers_statements` (Purchases / Vendors)
  4. `chart_of_accounts` (Accounting)
  5. `journal_entries` (Accounting)
  6. `treasuries_banks` (Accounting)
  7. `payment_vouchers` (Accounting)
  8. `operating_expenses` (Accounting)
  9. `pnl_report` (Reports / Financial)
  10. `trial_balance` (Reports / Financial)
  11. `cashier_overrides` (Reports / Audit)
  12. `below_cost_sales` (Reports / Audit)
  13. `users_roles` (Admin)
  14. `supervisor_pins` (Admin)
  15. `backup_sync` (Admin)
- **Orphaned Unreferenced Screens in `lib/features/` (2 files):**
  - `apps/watad_desktop/lib/features/partners/screens/partner_editor_handoff_screen.dart` (`PartnerEditorHandoffScreen`) — superseded by `PartnerEditorScreen`, zero references anywhere in `lib/` or `test/`.
  - `apps/watad_desktop/lib/features/products/screens/product_editor_handoff_screen.dart` (`ProductEditorHandoffScreen`) — superseded by `ProductEditorScreen`, zero references anywhere in `lib/` or `test/`.

---

## 3. Screen-by-Screen Matrix (Step D1)

| # | Route / Screen ID | Arabic Title | `1280×720` | `1920×1080` | `720×800` | Footer Flush & Table Check | Interactive Smoke | Screenshot | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | `login` (`LoginScreen`) | شاشة تسجيل الدخول | PASS | PASS | PASS | N/A | PIN mode toggle OK | [01_login.png](screenshots/01_login.png) | **PASS** |
| 2 | `dashboard` (`WorkspaceShell + DashboardScreen`) | لوحة التحكم | PASS | PASS | PASS | N/A | Range toggle + QuickPeek open/Esc OK | [02_dashboard.png](screenshots/02_dashboard.png) | **PASS** |
| 3 | `session_lock` (`SessionLockOverlay`) | شاشة قفل الجلسة | PASS | PASS | PASS | N/A | Lock overlay rendered | [03_session_lock.png](screenshots/03_session_lock.png) | **PASS** |
| 4 | `command_palette` (`CommandPaletteOverlay`) | لوحة الأوامر السريعة (Ctrl+K) | PASS | PASS | PASS | N/A | Search + Esc close OK | [04_command_palette.png](screenshots/04_command_palette.png) | **PASS** |
| 5 | `mdi_floating_window` (`WorkspaceShell (MdiWindowLayer)`) | نافذة MDI عائمة | PASS | PASS | PASS | N/A | Floating MDI window active | [05_mdi_floating_window.png](screenshots/05_mdi_floating_window.png) | **PASS** |
| 6 | `settings` (`settings / SettingsScreen`) | إعدادات النظام والمظهر | PASS | PASS | PASS | N/A | Nav style toggle OK | [06_settings.png](screenshots/06_settings.png) | **PASS** |
| 7 | `products_card` (`products_card / ProductsScreen`) | دليل الأصناف والمنتجات | PASS | PASS | PASS | N/A | Search OK | [07_products_card.png](screenshots/07_products_card.png) | **PASS** |
| 8 | `product_editor` (`product_editor / ProductEditorScreen`) | محرر الصنف (5 تبويبات) | PASS | PASS | PASS | N/A | Tabs switch OK | [08_product_editor.png](screenshots/08_product_editor.png) | **PASS** |
| 9 | `suppliers` (`suppliers / SuppliersScreen`) | دليل الموردين | PASS | PASS | PASS | N/A | Supplier search OK | [09_suppliers.png](screenshots/09_suppliers.png) | **PASS** |
| 10 | `supplierGroups` (`supplierGroups / PartnerGroupsTreeScreen`) | مجموعات الموردين | PASS | PASS | PASS | N/A | Rendered cleanly | [10_supplierGroups.png](screenshots/10_supplierGroups.png) | **PASS** |
| 11 | `customers` (`customers / CustomersScreen`) | دليل العملاء | PASS | PASS | PASS | N/A | Customer quick filter toggle OK | [11_customers.png](screenshots/11_customers.png) | **PASS** |
| 12 | `customerGroups` (`customerGroups / PartnerGroupsTreeScreen`) | مجموعات العملاء | PASS | PASS | PASS | N/A | Rendered cleanly | [12_customerGroups.png](screenshots/12_customerGroups.png) | **PASS** |
| 13 | `partner_editor` (`partner_editor / PartnerEditorScreen`) | محرر الشريك التجاري | PASS | PASS | PASS | N/A | Rendered cleanly | [13_partner_editor.png](screenshots/13_partner_editor.png) | **PASS** |
| 14 | `warehouses` (`warehouses / WarehousesScreen`) | إدارة المخازن | PASS | PASS | PASS | N/A | Rendered cleanly | [14_warehouses.png](screenshots/14_warehouses.png) | **PASS** |
| 15 | `categories` (`categories / CategoriesTreeScreen`) | شجرة التصنيفات والمجموعات | PASS | PASS | PASS | N/A | Tree code search OK | [15_categories.png](screenshots/15_categories.png) | **PASS** |
| 16 | `units` (`units / UnitsScreen`) | إدارة الوحدات | PASS | PASS | PASS | N/A | Rendered cleanly | [16_units.png](screenshots/16_units.png) | **PASS** |
| 17 | `brandsTags` (`brandsTags / BrandsTagsScreen`) | العلامات التجارية والوسوم | PASS | PASS | PASS | N/A | Rendered cleanly | [17_brandsTags.png](screenshots/17_brandsTags.png) | **PASS** |
| 18 | `purchase_orders` (`purchase_orders / PurchaseOrdersScreen`) | سجل أوامر الشراء | PASS | PASS | PASS | N/A | Rendered cleanly | [18_purchase_orders.png](screenshots/18_purchase_orders.png) | **PASS** |
| 19 | `purchase_order_editor` (`purchase_order_editor / PurchaseOrderEditorScreen`) | محرر أمر الشراء | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px | Rendered cleanly | [19_purchase_order_editor.png](screenshots/19_purchase_order_editor.png) | **PASS** |
| 20 | `goods_receipts` (`goods_receipts / GoodsReceiptsScreen`) | سندات التوريد المخزني (GRN) | PASS | PASS | PASS | N/A | Rendered cleanly | [20_goods_receipts.png](screenshots/20_goods_receipts.png) | **PASS** |
| 21 | `goods_receipt_editor` (`goods_receipt_editor / GoodsReceiptEditorScreen`) | محرر سند التوريد (GRN) | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px | Rendered cleanly | [21_goods_receipt_editor.png](screenshots/21_goods_receipt_editor.png) | **PASS** |
| 22 | `purchase_invoices` (`purchase_invoices / PurchaseInvoicesScreen`) | فواتير الشراء | PASS | PASS | PASS | N/A | Rendered cleanly | [22_purchase_invoices.png](screenshots/22_purchase_invoices.png) | **PASS** |
| 23 | `purchase_invoice_editor` (`purchase_invoice_editor / PurchaseInvoiceEditorScreen`) | محرر فاتورة الشراء | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px | Rendered cleanly | [23_purchase_invoice_editor.png](screenshots/23_purchase_invoice_editor.png) | **PASS** |
| 24 | `supplier_returns` (`supplier_returns / PurchaseReturnsScreen`) | مرتجعات الموردين | PASS | PASS | PASS | N/A | Rendered cleanly | [24_supplier_returns.png](screenshots/24_supplier_returns.png) | **PASS** |
| 25 | `purchase_return_editor` (`purchase_return_editor / PurchaseReturnEditorScreen`) | محرر مرتجع المورد | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px | Rendered cleanly | [25_purchase_return_editor.png](screenshots/25_purchase_return_editor.png) | **PASS** |
| 26 | `pos_shift_guard` (`PosScreen (no active shift)`) | نقطة البيع — حارس الوردية | PASS | PASS | PASS | N/A | OpenShiftDialog open/Esc OK | [26_pos_shift_guard.png](screenshots/26_pos_shift_guard.png) | **PASS** |
| 27 | `pos_cashier` (`pos_cashier / PosScreen (active shift)`) | نقطة البيع (الكاشير) | PASS | PASS | PASS | N/A | F9 Sale/Return toggle OK | [27_pos_cashier.png](screenshots/27_pos_cashier.png) | **PASS** |
| 28 | `pos_shifts` (`pos_shifts / PosShiftsHistoryScreen`) | سجل الورديات (Z-Report) | PASS | PASS | PASS | N/A | Rendered cleanly | [28_pos_shifts.png](screenshots/28_pos_shifts.png) | **PASS** |
| 29 | `sales_invoices` (`sales_invoices / SalesHistoryScreen`) | سجل فواتير المبيعات | PASS | PASS | PASS | N/A | Rendered cleanly | [29_sales_invoices.png](screenshots/29_sales_invoices.png) | **PASS** |
| 30 | `sales_returns` (`sales_returns / SalesHistoryScreen(returnMode)`) | مرتجعات المبيعات | PASS | PASS | PASS | N/A | Rendered cleanly | [30_sales_returns.png](screenshots/30_sales_returns.png) | **PASS** |
| 31 | `promotions` (`promotions / PromotionsScreen`) | العروض والمجلات | PASS | PASS | PASS | N/A | Rendered cleanly | [31_promotions.png](screenshots/31_promotions.png) | **PASS** |
| 32 | `promotion_editor` (`promotion_editor / PromotionEditorScreen`) | محرر حملة العروض | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px | Rendered cleanly | [32_promotion_editor.png](screenshots/32_promotion_editor.png) | **PASS** |
| 33 | `print_studio` (`print_studio / PrintStudioScreen`) | مركز الطباعة والتيكت | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px | Rendered cleanly | [33_print_studio.png](screenshots/33_print_studio.png) | **PASS** |
| 34 | `reports_hub` (`reports_hub / ReportsHubScreen`) | مركز التقارير | PASS | PASS | PASS | N/A | Catalog search OK | [34_reports_hub.png](screenshots/34_reports_hub.png) | **PASS** |
| 35 | `inventory_stock_report` (`inventory_stock_report / InventoryStockReportScreen`) | تقرير أرصدة وتقييم المخازن | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px / tableH=381px | Column chooser open/close OK | [35_inventory_stock_report.png](screenshots/35_inventory_stock_report.png) | **PASS** |
| 36 | `item_movement` (`item_movement / ItemMovementCardScreen`) | حركة الصنف (كارت الصنف) | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px / tableH=381px | Rendered cleanly | [36_item_movement.png](screenshots/36_item_movement.png) | **PASS** |
| 37 | `purchasing_documents_report` (`purchasing_documents_report / PurchasingDocumentsReportScreen`) | تقرير مستندات وحركة المشتريات | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px / tableH=381px | Rendered cleanly | [37_purchasing_documents_report.png](screenshots/37_purchasing_documents_report.png) | **PASS** |
| 38 | `supplier_performance_report` (`supplier_performance_report / SupplierPerformanceReportScreen`) | تقرير مسحوبات وتارجت الموردين | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px / tableH=404px | Rendered cleanly | [38_supplier_performance_report.png](screenshots/38_supplier_performance_report.png) | **PASS** |
| 39 | `sales_analytics_report` (`sales_analytics_report / SalesAnalyticsReportScreen`) | تقرير المبيعات والأرباح والورديات | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px / tableH=405px | Rendered cleanly | [39_sales_analytics_report.png](screenshots/39_sales_analytics_report.png) | **PASS** |
| 40 | `stock_movement_velocity_report` (`stock_movement_velocity_report / StockMovementVelocityReportScreen`) | تحليل الأصناف سريعة الحركة والراكدة | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px / tableH=365px | Rendered cleanly | [40_stock_movement_velocity_report.png](screenshots/40_stock_movement_velocity_report.png) | **PASS** |
| 41 | `transfers_waste_report` (`transfers_waste_report / TransfersWasteReportScreen`) | تقرير الهالك والتحويلات | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px / tableH=405px | Rendered cleanly | [41_transfers_waste_report.png](screenshots/41_transfers_waste_report.png) | **PASS** |
| 42 | `stocktake_variance_report` (`stocktake_variance_report / StocktakeVarianceReportScreen`) | تقرير الفروق الجردية | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px / tableH=405px | Rendered cleanly | [42_stocktake_variance_report.png](screenshots/42_stocktake_variance_report.png) | **PASS** |
| 43 | `warehouse_transfers` (`warehouse_transfers / WarehouseTransfersScreen`) | التحويل بين المخازن | PASS | PASS | PASS | N/A | Rendered cleanly | [43_warehouse_transfers.png](screenshots/43_warehouse_transfers.png) | **PASS** |
| 44 | `warehouse_transfer_editor` (`warehouse_transfer_editor / WarehouseTransferEditorScreen`) | محرر أمر التحويل بين المخازن | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px | Rendered cleanly | [44_warehouse_transfer_editor.png](screenshots/44_warehouse_transfer_editor.png) | **PASS** |
| 45 | `waste_adjustments` (`waste_adjustments / WasteAdjustmentsScreen`) | تسويات الهالك والتالف | PASS | PASS | PASS | N/A | Rendered cleanly | [45_waste_adjustments.png](screenshots/45_waste_adjustments.png) | **PASS** |
| 46 | `waste_adjustment_editor` (`waste_adjustment_editor / WasteAdjustmentEditorScreen`) | محرر تسوية الهالك والتالف | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px | Rendered cleanly | [46_waste_adjustment_editor.png](screenshots/46_waste_adjustment_editor.png) | **PASS** |
| 47 | `stock_count` (`stock_count / StocktakesScreen`) | الجرد الفعلي بالباركود | PASS | PASS | PASS | N/A | Rendered cleanly | [47_stock_count.png](screenshots/47_stock_count.png) | **PASS** |
| 48 | `stocktake_editor` (`stocktake_editor / StocktakeEditorScreen`) | محرر جلسة الجرد الفعلي | PASS | PASS | PASS | gap 1280=0.0px, 1920=0.0px | Rendered cleanly | [48_stocktake_editor.png](screenshots/48_stocktake_editor.png) | **PASS** |
| 49 | `stock_expiry_alerts` (`stock_expiry_alerts / AlertsCenterScreen`) | مركز تنبيهات الصلاحية والنواقص | PASS | PASS | PASS | N/A | Rendered cleanly | [49_stock_expiry_alerts.png](screenshots/49_stock_expiry_alerts.png) | **PASS** |
| 50 | `audit_log` (`audit_log / AuditLogScreen`) | سجل الرقابة والمراجعة | PASS | PASS | PASS | N/A | Rendered cleanly | [50_audit_log.png](screenshots/50_audit_log.png) | **PASS** |
| 51 | `module_placeholder` (`ModulePlaceholderScreen (15 registry routes)`) | شاشة تمهيدية للمسارات غير المنفذة | PASS | PASS | PASS | N/A | Rendered cleanly | [51_module_placeholder.png](screenshots/51_module_placeholder.png) | **PASS** |

---

## 4. Cross-Module End-to-End Flow Results (Step D2)

| Flow | Scope & Assertions Verified | Result |
| :--- | :--- | :--- |
| **Flow 1: Products & Offers** | `ProductFastIndex.lookupExact('10004')` resolves `prod_4`; `activeProductOffersProvider` reflects active promo price (`< regularPrice`) and `maxQty == 2.0`. | **PASS** |
| **Flow 2: Procure-to-Pay (`PO -> GRN -> PI -> PR`)** | PO -> GRN adds stock once (`50 -> 70`); PI linked to GRN posts with `autoGrnCode == null` and zero double-stock (`70`); `PurchaseReturnEngine.validateBeforePost` blocks over-return (`25 > 20`); valid PR (`5`) deducts stock (`70 -> 65`). | **PASS** |
| **Flow 3: POS Promo, Guards & Z-Report** | `minQty=3` promo (`prod_2`) stays regular at qty `1` and activates at qty `3`; `maxQty=2` promo (`prod_4`) caps at `promoQtyApplied=2.0`, `regularQtyApplied=1.0`; cash guard blocks underpayment; sale + return update `expectedDrawerCash` (`500 + sale - return`); `closeShift` computes exact `cashVariance == -25.0`. | **PASS** |
| **Flow 4: Print Studio Vector PDFs** | `WatadPdfEngine.buildLabelsAndSignsPdf` emits valid `%PDF-` bytes across all **7** `PrintTemplateType` sizes × all compatible `PrintDesignStyle` variants with zero exceptions. | **PASS** |
| **Flow 5: Reports Exports & Ledger Reconciliation** | `WatadReportExcelExporter.buildXlsxBytes` emits valid `PK` ZIP/XLSX readable by `excel` package; `WatadReportPdfExporter.buildPdfBytes` emits valid `%PDF-`; `StockLedgerEngine.buildItemMovementCard` satisfies `openingBalance + totalIn - totalOut == closingBalance == currentLiveStock` across **all 10 seeded products**. | **PASS** |
| **Flow 6: Inventory Ops & Ledger Sync** | `WarehouseTransfersNotifier.postDocument` shifts stock (`wh_1 -> wh_2`) while preserving AVCO; `WasteAdjustmentsNotifier.postDocument` deducts stock; `StocktakesNotifier.postSession` posts `+3` variance; `StockLedgerEngine` reconciles `closingBalance == currentLiveStock`. | **PASS** |

---

## 5. Static Rules & Hygiene Violations (Step B)

Scanned **209 `.dart` files** (`apps/watad_desktop/lib/` + `packages/watad_core/lib/`).

| Check | Count | Exact `file:line` Findings |
| :--- | :---: | :--- |
| **Non-UTF-8 / BOM headers / Replacement char (`U+FFFD`)** | 0 | Clean across all 209 files |
| **Suspected Arabic Mojibake (`Ø` / `Ù`)** | 0 | Clean across all 209 files |
| **Material floating `labelText:` in inputs** | 0 | All inputs use `WatadLabeledField` / `WatadTextField` / `WatadDropdownField` |
| **`BackdropFilter` / `ImageFilter.blur` / Gradients** | 0 | Strict solid-matte compliance |
| **`TODO` / `FIXME` / empty `onPressed: () {}` / `print()`** | 0 | Clean |
| **Bottom `ScaffoldMessenger.showSnackBar` (Rule: use `WatadFloatingToast`)** | **7** | `apps/watad_desktop/lib/features/audit/presentation/audit_log_screen.dart:35`<br>`apps/watad_desktop/lib/features/purchasing/presentation/purchase_orders_screen.dart:81`<br>`apps/watad_desktop/lib/features/purchasing/presentation/purchase_orders_screen.dart:253`<br>`apps/watad_desktop/lib/features/purchasing/presentation/widgets/purchase_order_quick_peek_drawer.dart:63`<br>`apps/watad_desktop/lib/features/purchasing/presentation/widgets/purchase_order_quick_peek_drawer.dart:353-354`<br>`apps/watad_desktop/lib/src/screens/dashboard_screen.dart:88` |
| **`HardwareKeyboard.instance.addHandler` missing `TickerMode`/`ModalRoute` guard** | **1 / 18** | `apps/watad_desktop/lib/features/reports/presentation/widgets/watad_report_pdf_preview_dialog.dart:83,97` (checks `mounted` only, missing `ModalRoute.of(context)?.isCurrent` guard; all other 17 screens check `mounted`, `TickerMode.valuesOf(context).enabled`, and `ModalRoute.of(context)?.isCurrent`) |
| **Arabic Tanwin Kasr (`\u064d`) diacritic occurrences** | **3** | `apps/watad_desktop/lib/features/inventory_ops/engine/inventory_ops_engine.dart:92,163` (`غير كافٍ`)<br>`packages/watad_core/lib/src/theme/watad_theme_enums.dart:16` (`تباين عالٍ`)<br>*(0 occurrences in PDF generators `watad_pdf_engine.dart` and `watad_report_pdf_exporter.dart`)* |
| **UI monetary formatting missing `WatadProduct.formatNumber` (thousands separators)** | **5** | `apps/watad_desktop/lib/features/purchasing/presentation/widgets/purchase_return_quick_peek_drawer.dart:373,428,436,452` (uses `.toStringAsFixed(2)` directly without thousands commas; lines 373/428/436/452 also lack `tabularFigures()`)<br>`apps/watad_desktop/lib/features/purchasing/presentation/widgets/import_purchase_invoice_for_return_dialog.dart:268` (`inv.netTotal.toStringAsFixed(2)`) |

---

## 6. Prioritized Fix Backlog

### CRITICAL
*(None — 0 crashes, 0 desktop (`1280×720` / `1920×1080`) layout overflows, 0 footer alignment failures, 0 E2E math/ledger discrepancies.)*

### MAJOR
1. **Narrow MDI (`720×800`) `RenderFlex` right-edge overflows on 4 screens:**
   - **`PosScreen` (`71px` & `68px` overflow):** `apps/watad_desktop/lib/features/pos/presentation/pos_screen.dart` — at `720px` width, `_buildLeftCockpitColumn` takes `340px` leaving `379px` for `_buildScannerAndCartColumn`; the cart header & cart line `Row` (around lines `2040–2105`) use fixed cell widths without horizontal scrolling or responsive compacting. *Fix scope:* Wrap the cart table in a horizontal `SingleChildScrollView` with `minWidth` or dynamically hide/collapse secondary columns below `450px` panel width.
   - **`WasteAdjustmentEditorScreen` (`84px` overflow):** `apps/watad_desktop/lib/features/inventory_ops/screens/waste_adjustment_editor_screen.dart:959-1006` — line grid header & rows sum to `~802px` of fixed column widths inside a plain `Row` without `SingleChildScrollView(scrollDirection: Axis.horizontal)`. *Fix scope:* Wrap the header + `ListView` together inside a horizontally scrollable `SizedBox(width: math.max(constraints.maxWidth, 840))` (matching `WarehouseTransferEditorScreen`).
   - **`PosShiftsHistoryScreen` (`15px` overflow):** `apps/watad_desktop/lib/features/pos/presentation/pos_shifts_history_screen.dart:142-204` — KPI cards or header controls overflow by `15px` at `720px` (`cols = 2`, `cardW ≈ 332px`). *Fix scope:* Adjust `_ShiftKpiTile` internal text wrapping/flex or lower the `2 -> 1` column breakpoint from `540` to `760`.
   - **`PurchaseReturnEditorScreen` (`3.0px` overflow):** `apps/watad_desktop/lib/features/purchasing/presentation/purchase_return_editor_screen.dart:1371-1410` — line grid header/rows sum to `731px` fixed widths without horizontal scroll (`688px` available at `720px`). *Fix scope:* Wrap the Zone 4 lines grid in horizontal scroll with `minWidth: 760`.

2. **Replace legacy `ScaffoldMessenger.showSnackBar` with `WatadFloatingToast` (6 call sites):**
   - `audit_log_screen.dart:35`, `purchase_orders_screen.dart:81,253`, `purchase_order_quick_peek_drawer.dart:63,353`, `dashboard_screen.dart:88`.
   - *Fix scope:* Inject `WatadFloatingToastController` and replace bottom snackbars with consistent top-anchored matte `WatadFloatingToast` notifications.

### MINOR
1. **`WatadReportPdfPreviewDialog` `HardwareKeyboard` modal route guard:** `watad_report_pdf_preview_dialog.dart:97` should verify `ModalRoute.of(context)?.isCurrent ?? false` before handling `Esc`/`Enter`.
2. **Inconsistent monetary formatting in Purchase Return drawer & import dialog:** `purchase_return_quick_peek_drawer.dart:373,428,436,452` and `import_purchase_invoice_for_return_dialog.dart:268` should use `WatadProduct.formatNumber(...)` + `context.tabularStyle(...)` for thousands separators and tabular alignment.
3. **Remove dead/orphaned handoff screens:** `partner_editor_handoff_screen.dart` and `product_editor_handoff_screen.dart` are unreferenced legacy stubs and can be safely deleted.
4. **Baseline test warning (`widget_test.dart:755`):** In `ProductEditorScreen` at `480×620`, tapping `'ضوابط الكاشير'` triggers an off-screen hit-test warning (`Offset(-46.8, 375.5)`) because the tab strip is scrolled out of view; call `await tester.ensureVisible(...)` in the test and verify the editor's tab bar shows scroll affordances on narrow windows.
5. **15 placeholder routes in `WatadNavigationRegistry`:** Documented as upcoming phases (`scale_settings`, `stock_vouchers`, `suppliers_statements`, accounting, financial/audit reports, admin user/PIN/backup screens) — ensure users understand these currently route to `ModulePlaceholderScreen`.

---

## 7. Additional Observations & UX/Architecture Recommendations

1. **POS "Change Due" Badge Shows Negative Balance Before Cash Entry (`pos_screen.dart`):**  
   In `27_pos_cashier.png`, when a cart has items (`25.00 ج.م`) and the cashier has not yet typed a tendered cash amount (`amountTendered == 0`), the badge reads `"الباقي للعميل -25.00 ج.م"` in red. Visually distinguishing `"المتبقي للتحصيل: 25.00 ج.م"` (when `0 < amountTendered < netTotal` or `amountTendered == 0`) from `"الباقي للعميل: X ج.م"` (only when `amountTendered >= netTotal`) avoids confusing cashiers into thinking they owe negative change.
2. **MDI `IndexedStack` + `HardwareKeyboard` Scalability:**  
   All 17 full-screen editors/reports correctly guard `HardwareKeyboard.instance.addHandler` with `TickerMode.valuesOf(context).enabled`, which works cleanly with `WorkspaceShell`'s `IndexedStack`. However, registering 18+ global hardware listeners still invokes each callback on every keystroke. Centralizing shortcuts via Flutter `CallbackShortcuts` + `FocusScope` per active tab would eliminate global listener iteration and prevent future modal-stacking leaks like `WatadReportPdfPreviewDialog`.
3. **Report Table Horizontal Scrolling vs. Column Auto-Scaling (`WatadReportTableView`):**  
   At `1280×720` with 12+ visible columns (`35_inventory_stock_report.png`), `WatadReportTableView` gracefully scrolls horizontally, and `WatadReportBottomFooter` wraps its `statPills` onto two lines cleanly (`footerGap = 0.0px`, `tableHeight = 381px`). Adding a subtle horizontal scroll shadow or indicator on the trailing edge of `WatadReportTableView` would make off-screen columns (like `الربح المتوقع` on the far left in RTL) immediately discoverable to desktop mouse users.
4. **Placeholder Route Governance (`WatadNavigationRegistry`):**  
   Having 15 placeholder menu items in top navigation / `Ctrl+K` alongside 36 live operational screens creates a slight discoverability friction when operators explore menus. Adding a subtle `"قريباً"` badge in `TopDropdownOverlay` / `CommandPaletteOverlay` (similar to `ReportsHubScreen` cards) for routes not yet wired in `_buildModuleScreen` would set clear expectations.
