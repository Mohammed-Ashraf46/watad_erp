import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../master_data/models/master_data_models.dart';
import '../models/partner_models.dart';
import '../providers/partner_groups_provider.dart';
import '../providers/partners_provider.dart';

/// Reusable two-pane Hierarchy Tree Screen for both Supplier Groups and
/// Customer Groups (`مجموعات الموردين` / `مجموعات العملاء`).
class PartnerGroupsTreeScreen extends ConsumerStatefulWidget {
  const PartnerGroupsTreeScreen({
    super.key,
    required this.kind,
  });

  final PartnerGroupKind kind;

  @override
  ConsumerState<PartnerGroupsTreeScreen> createState() =>
      _PartnerGroupsTreeScreenState();
}

class _PartnerGroupsTreeScreenState
    extends ConsumerState<PartnerGroupsTreeScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _nameArCtrl = TextEditingController();
  final TextEditingController _nameEnCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  // Supplier group defaults
  final TextEditingController _paymentDaysCtrl = TextEditingController();
  final TextEditingController _supDiscountCtrl = TextEditingController();

  // Customer group defaults
  final TextEditingController _creditLimitCtrl = TextEditingController();
  final TextEditingController _custDiscountCtrl = TextEditingController();

  String _query = '';
  final Set<String> _expandedIds = <String>{};

  String? _selectedId;
  bool _isCreating = false;
  String? _formParentId;
  MasterSemanticColor _formColor = MasterSemanticColor.emerald;
  bool _formActive = true;

  PaymentPolicy _formPaymentPolicy = PaymentPolicy.credit;
  PriceTier _formPriceTier = PriceTier.retail;
  bool _formAllowCredit = false;
  String? _formError;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final groups = ref
          .read(partnerGroupsProvider.notifier)
          .groupsForKind(widget.kind);
      for (final g in groups) {
        if (g.parentId == null) {
          _expandedIds.add(g.id);
        }
      }
      if (groups.isNotEmpty) {
        _selectGroup(groups.first);
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _codeCtrl.dispose();
    _nameArCtrl.dispose();
    _nameEnCtrl.dispose();
    _notesCtrl.dispose();
    _paymentDaysCtrl.dispose();
    _supDiscountCtrl.dispose();
    _creditLimitCtrl.dispose();
    _custDiscountCtrl.dispose();
    super.dispose();
  }

  void _selectGroup(WatadPartnerGroup group) {
    setState(() {
      _isCreating = false;
      _selectedId = group.id;
      _formParentId = group.parentId;
      _formColor = group.semanticColorKey;
      _formActive = group.isActive;
      _codeCtrl.text = group.code;
      _nameArCtrl.text = group.nameAr;
      _nameEnCtrl.text = group.nameEn;
      _notesCtrl.text = group.notes;

      _formPaymentPolicy = group.defaultPaymentPolicy;
      _paymentDaysCtrl.text = '${group.defaultPaymentDays}';
      _supDiscountCtrl.text =
          group.defaultInvoiceDiscountPercent.toStringAsFixed(1);

      _formPriceTier = group.defaultPriceTier;
      _formAllowCredit = group.defaultAllowCredit;
      _creditLimitCtrl.text = group.defaultCreditLimit.toStringAsFixed(0);
      _custDiscountCtrl.text =
          group.defaultDiscountPercent.toStringAsFixed(1);

      _formError = null;
      _statusMessage = null;
    });
  }

  void _startCreateRoot() {
    setState(() {
      _isCreating = true;
      _selectedId = null;
      _formParentId = null;
      _formColor = widget.kind == PartnerGroupKind.supplierGroup
          ? MasterSemanticColor.indigo
          : MasterSemanticColor.emerald;
      _formActive = true;
      _codeCtrl.clear();
      _nameArCtrl.clear();
      _nameEnCtrl.clear();
      _notesCtrl.clear();

      _formPaymentPolicy = PaymentPolicy.credit;
      _paymentDaysCtrl.text = '30';
      _supDiscountCtrl.text = '0.0';

      _formPriceTier = PriceTier.retail;
      _formAllowCredit = false;
      _creditLimitCtrl.text = '0';
      _custDiscountCtrl.text = '0.0';

      _formError = null;
      _statusMessage = null;
    });
  }

  void _startCreateChild(WatadPartnerGroup parent) {
    setState(() {
      _isCreating = true;
      _selectedId = null;
      _formParentId = parent.id;
      _formColor = parent.semanticColorKey;
      _formActive = true;
      _expandedIds.add(parent.id);
      _codeCtrl.clear();
      _nameArCtrl.clear();
      _nameEnCtrl.clear();
      _notesCtrl.clear();

      _formPaymentPolicy = parent.defaultPaymentPolicy;
      _paymentDaysCtrl.text = '${parent.defaultPaymentDays}';
      _supDiscountCtrl.text =
          parent.defaultInvoiceDiscountPercent.toStringAsFixed(1);

      _formPriceTier = parent.defaultPriceTier;
      _formAllowCredit = parent.defaultAllowCredit;
      _creditLimitCtrl.text = parent.defaultCreditLimit.toStringAsFixed(0);
      _custDiscountCtrl.text =
          parent.defaultDiscountPercent.toStringAsFixed(1);

      _formError = null;
      _statusMessage = null;
    });
  }

  void _saveForm() {
    final notifier = ref.read(partnerGroupsProvider.notifier);
    final input = WatadPartnerGroup(
      id: _isCreating ? '' : (_selectedId ?? ''),
      code: _codeCtrl.text.trim(),
      nameAr: _nameArCtrl.text.trim(),
      nameEn: _nameEnCtrl.text.trim(),
      parentId: _formParentId,
      kind: widget.kind,
      semanticColorKey: _formColor,
      isActive: _formActive,
      notes: _notesCtrl.text.trim(),
      defaultPaymentPolicy: _formPaymentPolicy,
      defaultPaymentDays: int.tryParse(_paymentDaysCtrl.text.trim()) ?? 0,
      defaultInvoiceDiscountPercent:
          double.tryParse(_supDiscountCtrl.text.trim()) ?? 0,
      defaultPriceTier: _formPriceTier,
      defaultAllowCredit: _formAllowCredit,
      defaultCreditLimit: double.tryParse(_creditLimitCtrl.text.trim()) ?? 0,
      defaultDiscountPercent:
          double.tryParse(_custDiscountCtrl.text.trim()) ?? 0,
    );

    final err = notifier.upsertGroup(input);
    if (err != null) {
      setState(() {
        _formError = err;
        _statusMessage = null;
      });
      return;
    }

    final saved = ref
        .read(partnerGroupsProvider)
        .firstWhere((g) => g.kind == widget.kind && g.code == input.code);
    _selectGroup(saved);
    setState(() {
      _statusMessage = 'تم حفظ بيانات المجموعة بنجاح.';
    });
  }

  void _deleteSelected() {
    final id = _selectedId;
    if (id == null) return;
    final assigned = ref
        .read(partnersProvider.notifier)
        .countPartnersInGroup(id, widget.kind);
    final err = ref
        .read(partnerGroupsProvider.notifier)
        .deleteGroup(id, assignedPartnerCount: assigned);
    if (err != null) {
      setState(() {
        _formError = err;
        _statusMessage = null;
      });
      return;
    }
    final remaining =
        ref.read(partnerGroupsProvider.notifier).groupsForKind(widget.kind);
    if (remaining.isNotEmpty) {
      _selectGroup(remaining.first);
    } else {
      _startCreateRoot();
    }
    setState(() {
      _statusMessage = 'تم حذف المجموعة.';
    });
  }

  void _expandAll() {
    final groups = ref
        .read(partnerGroupsProvider.notifier)
        .groupsForKind(widget.kind);
    setState(() {
      _expandedIds
        ..clear()
        ..addAll(groups.map((g) => g.id));
    });
  }

  void _collapseAll() {
    setState(() => _expandedIds.clear());
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    ref.watch(partnerGroupsProvider);
    ref.watch(partnersProvider);

    final notifier = ref.read(partnerGroupsProvider.notifier);
    final partnersNotifier = ref.read(partnersProvider.notifier);
    final allGroups = notifier.groupsForKind(widget.kind);
    final filtered = notifier.search(widget.kind, _query);
    final isSupplier = widget.kind == PartnerGroupKind.supplierGroup;
    final accentPalette = isSupplier ? colors.indigo : colors.emerald;

    return Padding(
      padding: EdgeInsets.all(spacing.lg),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 860;

          final treePane = Container(
            padding: EdgeInsets.all(spacing.md),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: colors.border, width: 1),
              borderRadius: BorderRadius.circular(spacing.borderRadius),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: accentPalette.tintBg,
                        border: Border.all(
                          color: accentPalette.tintBorder,
                          width: 1,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Icon(
                        Icons.account_tree_outlined,
                        size: 15,
                        color: accentPalette.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.kind.labelAr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      onPressed: _expandAll,
                      tooltip: 'توسيع الكل',
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      constraints: const BoxConstraints.tightFor(
                        width: 30,
                        height: 30,
                      ),
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.unfold_more_outlined,
                        size: 16,
                        color: colors.textSecondary,
                      ),
                    ),
                    IconButton(
                      onPressed: _collapseAll,
                      tooltip: 'طي الكل',
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      constraints: const BoxConstraints.tightFor(
                        width: 30,
                        height: 30,
                      ),
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.unfold_less_outlined,
                        size: 16,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                WatadTextField(
                  controller: _searchCtrl,
                  hintText: 'بحث بالكود الرقمي أو اسم المجموعة...',
                  prefixIcon: Icon(
                    Icons.search_outlined,
                    size: 16,
                    color: colors.textMuted,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _startCreateRoot,
                      icon: const Icon(Icons.add, size: 15),
                      label: const Text('+ مجموعة رئيسية'),
                    ),
                    if (_selectedId != null && !_isCreating)
                      OutlinedButton.icon(
                        onPressed: () {
                          final parent = notifier.byId(_selectedId);
                          if (parent != null) _startCreateChild(parent);
                        },
                        icon: const Icon(
                          Icons.subdirectory_arrow_left_outlined,
                          size: 15,
                        ),
                        label: const Text('+ مجموعة فرعية'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Divider(height: 1, color: colors.border),
                const SizedBox(height: 6),
                Expanded(
                  child: _query.trim().isNotEmpty
                      ? ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 2),
                          itemBuilder: (context, index) {
                            final node = filtered[index];
                            return _GroupTreeRow(
                              group: node,
                              depth: 0,
                              hasChildren: false,
                              isExpanded: false,
                              isSelected:
                                  !_isCreating && _selectedId == node.id,
                              partnerCount: partnersNotifier
                                  .countPartnersInGroup(node.id, widget.kind),
                              onToggleExpand: () {},
                              onSelect: () => _selectGroup(node),
                              onAddChild: () => _startCreateChild(node),
                            );
                          },
                        )
                      : ListView(
                          children: _buildTreeRows(
                            notifier: notifier,
                            partnersNotifier: partnersNotifier,
                            parentId: null,
                            depth: 0,
                          ),
                        ),
                ),
              ],
            ),
          );

          final selectedGroup =
              _selectedId != null ? notifier.byId(_selectedId) : null;
          final ancestors = _isCreating
              ? notifier.ancestorsOf(_formParentId)
              : notifier.ancestorsOf(_selectedId);

          final inspectorPane = Container(
            padding: EdgeInsets.all(spacing.lg),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: colors.border, width: 1),
              borderRadius: BorderRadius.circular(spacing.borderRadius),
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isCreating
                                  ? (_formParentId == null
                                      ? 'إضافة مجموعة رئيسية جديدة'
                                      : 'إضافة مجموعة فرعية جديدة')
                                  : (selectedGroup?.nameAr ?? 'تفاصيل المجموعة'),
                              style: textTheme.titleLarge,
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  widget.kind.labelAr,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colors.textMuted,
                                  ),
                                ),
                                for (final a in ancestors) ...[
                                  Icon(
                                    Icons.chevron_left,
                                    size: 14,
                                    color: colors.textMuted,
                                  ),
                                  Text(
                                    '${a.code} ${a.nameAr}',
                                    style: context.tabularStyle(
                                      textTheme.labelSmall?.copyWith(
                                        color: accentPalette.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (!_isCreating && selectedGroup != null)
                        OutlinedButton.icon(
                          onPressed: _deleteSelected,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: colors.rose.primary,
                            side: BorderSide(color: colors.rose.tintBorder),
                          ),
                          icon: const Icon(Icons.delete_outline, size: 15),
                          label: const Text('حذف'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.blue.tintBg,
                      border: Border.all(
                        color: colors.blue.tintBorder,
                        width: 1,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: colors.blue.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isSupplier
                                ? 'الإعدادات الافتراضية للمجموعة (سياسة السداد، مهلة السداد، وخصم الفاتورة) تُورّث تلقائياً للموردين الجدد المنتمين لها.'
                                : 'الإعدادات الافتراضية للمجموعة (شريحة السعر، السماح بالآجل، حد الائتمان، والخصم) تُورّث تلقائياً للعملاء الجدد المنتمين لها.',
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.blue.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_formError != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.rose.tintBg,
                        border: Border.all(
                          color: colors.rose.tintBorder,
                          width: 1,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _formError!,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.rose.primary,
                        ),
                      ),
                    ),
                  ],
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.emerald.tintBg,
                        border: Border.all(
                          color: colors.emerald.tintBorder,
                          width: 1,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _statusMessage!,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.emerald.primary,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  const WatadFormSection(title: 'البيانات الأساسية'),
                  const SizedBox(height: 16),
                  _ResponsiveFieldRow(
                    first: WatadTextField(
                      controller: _codeCtrl,
                      label: 'الكود الرقمي *',
                      hintText: '101',
                      keyboardType: TextInputType.number,
                      textStyle: context.tabularStyle(textTheme.bodyMedium),
                    ),
                    second: WatadDropdownField<String?>(
                      label: 'المجموعة الأب',
                      value: allGroups.any((g) => g.id == _formParentId)
                          ? _formParentId
                          : null,
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('مجموعة رئيسية (بدون أب)'),
                        ),
                        for (final g in allGroups)
                          if (g.id != _selectedId)
                            DropdownMenuItem<String?>(
                              value: g.id,
                              child: Text('${g.code} • ${g.nameAr}'),
                            ),
                      ],
                      onChanged: (v) => setState(() => _formParentId = v),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _ResponsiveFieldRow(
                    first: WatadTextField(
                      controller: _nameArCtrl,
                      label: 'الاسم العربي *',
                      hintText: isSupplier ? 'شركات مصنّعة' : 'عملاء VIP',
                    ),
                    second: WatadTextField(
                      controller: _nameEnCtrl,
                      label: 'الاسم الإنجليزي',
                      hintText: isSupplier ? 'Manufacturers' : 'VIP Customers',
                    ),
                  ),
                  const SizedBox(height: 16),
                  _ResponsiveFieldRow(
                    first: WatadDropdownField<MasterSemanticColor>(
                      label: 'اللون الدلالي',
                      value: _formColor,
                      items: [
                        for (final c in MasterSemanticColor.values)
                          DropdownMenuItem(
                            value: c,
                            child: Text(c.labelAr),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _formColor = v);
                      },
                    ),
                    second: WatadToggleRow(
                      label: 'مجموعة نشطة',
                      value: _formActive,
                      onChanged: (v) => setState(() => _formActive = v),
                    ),
                  ),
                  const SizedBox(height: 20),
                  WatadFormSection(
                    title: isSupplier
                        ? 'السياسة الافتراضية الموروثة للموردين'
                        : 'السياسة الافتراضية الموروثة للعملاء',
                  ),
                  const SizedBox(height: 16),
                  if (isSupplier) ...[
                    _ResponsiveFieldRow(
                      first: WatadDropdownField<PaymentPolicy>(
                        label: 'سياسة السداد الافتراضية',
                        value: _formPaymentPolicy,
                        items: [
                          for (final p in PaymentPolicy.values)
                            DropdownMenuItem(
                              value: p,
                              child: Text(p.labelAr),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _formPaymentPolicy = v);
                          }
                        },
                      ),
                      second: WatadTextField(
                        controller: _paymentDaysCtrl,
                        label: 'مهلة السداد الافتراضية (يوم)',
                        keyboardType: TextInputType.number,
                        textStyle: context.tabularStyle(textTheme.bodyMedium),
                      ),
                    ),
                    const SizedBox(height: 16),
                    WatadTextField(
                      controller: _supDiscountCtrl,
                      label: 'خصم الفاتورة الثابت الافتراضي (%)',
                      keyboardType: TextInputType.number,
                      textStyle: context.tabularStyle(textTheme.bodyMedium),
                    ),
                  ] else ...[
                    _ResponsiveFieldRow(
                      first: WatadDropdownField<PriceTier>(
                        label: 'شريحة التسعير الافتراضية',
                        value: _formPriceTier,
                        items: [
                          for (final t in PriceTier.values)
                            DropdownMenuItem(
                              value: t,
                              child: Text(t.labelAr),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _formPriceTier = v);
                        },
                      ),
                      second: WatadToggleRow(
                        label: 'السماح بالبيع الآجل افتراضياً',
                        value: _formAllowCredit,
                        onChanged: (v) => setState(() => _formAllowCredit = v),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _ResponsiveFieldRow(
                      first: WatadTextField(
                        controller: _creditLimitCtrl,
                        label: 'حد الائتمان الافتراضي (ج.م)',
                        keyboardType: TextInputType.number,
                        textStyle: context.tabularStyle(textTheme.bodyMedium),
                      ),
                      second: WatadTextField(
                        controller: _custDiscountCtrl,
                        label: 'نسبة الخصم الثابت الافتراضية (%)',
                        keyboardType: TextInputType.number,
                        textStyle: context.tabularStyle(textTheme.bodyMedium),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  WatadTextField(
                    controller: _notesCtrl,
                    label: 'ملاحظات المجموعة',
                    hintText: 'تفاصيل أو تعليمات خاصة بهذه المجموعة...',
                    maxLines: 2,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      FilledButton.icon(
                        onPressed: _saveForm,
                        icon: const Icon(Icons.save_outlined, size: 16),
                        label: Text(
                          _isCreating ? 'حفظ المجموعة الجديدة' : 'حفظ التعديلات',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );

          if (isWide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 380, child: treePane),
                const SizedBox(width: 12),
                Expanded(child: inspectorPane),
              ],
            );
          }

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 360, child: treePane),
                const SizedBox(height: 12),
                inspectorPane,
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildTreeRows({
    required PartnerGroupsNotifier notifier,
    required PartnersNotifier partnersNotifier,
    required String? parentId,
    required int depth,
  }) {
    final children = notifier.childrenOf(widget.kind, parentId);
    final widgets = <Widget>[];
    for (final node in children) {
      final hasChildren = notifier.hasChildren(node.id);
      final isExpanded = _expandedIds.contains(node.id);
      widgets.add(
        _GroupTreeRow(
          group: node,
          depth: depth,
          hasChildren: hasChildren,
          isExpanded: isExpanded,
          isSelected: !_isCreating && _selectedId == node.id,
          partnerCount:
              partnersNotifier.countPartnersInGroup(node.id, widget.kind),
          onToggleExpand: () {
            setState(() {
              if (isExpanded) {
                _expandedIds.remove(node.id);
              } else {
                _expandedIds.add(node.id);
              }
            });
          },
          onSelect: () => _selectGroup(node),
          onAddChild: () => _startCreateChild(node),
        ),
      );
      if (hasChildren && isExpanded) {
        widgets.addAll(
          _buildTreeRows(
            notifier: notifier,
            partnersNotifier: partnersNotifier,
            parentId: node.id,
            depth: depth + 1,
          ),
        );
      }
    }
    return widgets;
  }
}

class _GroupTreeRow extends StatelessWidget {
  const _GroupTreeRow({
    required this.group,
    required this.depth,
    required this.hasChildren,
    required this.isExpanded,
    required this.isSelected,
    required this.partnerCount,
    required this.onToggleExpand,
    required this.onSelect,
    required this.onAddChild,
  });

  final WatadPartnerGroup group;
  final int depth;
  final bool hasChildren;
  final bool isExpanded;
  final bool isSelected;
  final int partnerCount;
  final VoidCallback onToggleExpand;
  final VoidCallback onSelect;
  final VoidCallback onAddChild;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final palette = group.semanticColorKey.resolve(colors);

    return InkWell(
      onTap: onSelect,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        margin: const EdgeInsets.only(bottom: 2),
        padding: EdgeInsetsDirectional.only(
          start: 8.0 + depth * 18.0,
          end: 8,
          top: 7,
          bottom: 7,
        ),
        decoration: BoxDecoration(
          color: isSelected ? colors.blue.tintBg : Colors.transparent,
          border: Border.all(
            color: isSelected ? colors.blue.tintBorder : Colors.transparent,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            if (hasChildren)
              InkWell(
                onTap: onToggleExpand,
                child: Icon(
                  isExpanded
                      ? Icons.keyboard_arrow_down
                      : Icons.chevron_left,
                  size: 16,
                  color: colors.textSecondary,
                ),
              )
            else
              const SizedBox(width: 16),
            const SizedBox(width: 4),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: palette.primary,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: colors.panel,
                border: Border.all(color: colors.border, width: 1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                group.code,
                style: context.tabularStyle(
                  textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                group.nameAr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: group.isActive ? colors.textPrimary : colors.textMuted,
                ),
              ),
            ),
            if (partnerCount > 0) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: palette.tintBg,
                  border: Border.all(color: palette.tintBorder, width: 1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '$partnerCount',
                  style: context.tabularStyle(
                    textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: palette.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
            IconButton(
              onPressed: onAddChild,
              tooltip: 'إضافة مجموعة فرعية',
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              constraints: const BoxConstraints.tightFor(width: 24, height: 24),
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.add,
                size: 14,
                color: colors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResponsiveFieldRow extends StatelessWidget {
  const _ResponsiveFieldRow({
    required this.first,
    required this.second,
  });

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 460) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              first,
              const SizedBox(height: 14),
              second,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: first),
            const SizedBox(width: 14),
            Expanded(child: second),
          ],
        );
      },
    );
  }
}
