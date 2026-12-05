import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// A form-styled selector field that opens a searchable dialog list.
///
/// Designed for large datasets (trainees, enrollments) inside modal dialogs
/// without suffering from overlay clipping or slow manual dropdown scrolling.
class SearchableSelectorField<T> extends StatelessWidget {
  final List<T> items;
  final String? selectedValue;
  final String Function(T item) itemValue;
  final String Function(T item) itemLabel;
  final String? Function(T item)? itemSubtitle;
  final bool Function(T item, String normalizedQuery)? searchMatcher;
  final String labelText;
  final String hintText;
  final String searchHintText;
  final String emptyText;
  final IconData prefixIcon;
  final void Function(T? selected) onChanged;

  const SearchableSelectorField({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.itemValue,
    required this.itemLabel,
    required this.labelText,
    required this.onChanged,
    this.itemSubtitle,
    this.searchMatcher,
    this.hintText = 'ابحث واختر...',
    this.searchHintText = 'ابحث بالاسم أو الكود...',
    this.emptyText = 'لا توجد نتائج مطابقة',
    this.prefixIcon = Icons.person_outline,
  });

  T? _findSelected() {
    if (selectedValue == null) return null;
    for (final item in items) {
      if (itemValue(item) == selectedValue) return item;
    }
    return null;
  }

  Future<void> _openPicker(BuildContext context) async {
    final picked = await showDialog<T>(
      context: context,
      builder: (dialogContext) => _SearchablePickerDialog<T>(
        items: items,
        selectedValue: selectedValue,
        itemValue: itemValue,
        itemLabel: itemLabel,
        itemSubtitle: itemSubtitle,
        searchMatcher: searchMatcher,
        title: labelText,
        searchHintText: searchHintText,
        emptyText: emptyText,
        onSelect: (item) => Navigator.pop(dialogContext, item),
        onClose: () => Navigator.pop(dialogContext),
      ),
    );
    if (picked != null) {
      onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _findSelected();
    final hasValue = selected != null;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _openPicker(context),
      child: InputDecorator(
        isEmpty: !hasValue,
        decoration: InputDecoration(
          labelText: labelText,
          labelStyle: const TextStyle(
            color: AppColors.textSecondary,
            fontFamily: 'Cairo',
          ),
          prefixIcon: Icon(prefixIcon, color: AppColors.gold),
          suffixIcon: hasValue
              ? IconButton(
                  tooltip: 'مسح الاختيار',
                  icon: const Icon(
                    Icons.close,
                    color: AppColors.textSecondary,
                    size: 18,
                  ),
                  onPressed: () => onChanged(null),
                )
              : const Icon(Icons.search, color: AppColors.gold, size: 20),
          filled: true,
          fillColor: AppColors.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.divider),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.divider),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.gold, width: 2),
          ),
        ),
        child: Text(
          hasValue ? itemLabel(selected) : hintText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: hasValue ? AppColors.textPrimary : AppColors.textSecondary,
            fontFamily: 'Cairo',
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _SearchablePickerDialog<T> extends StatefulWidget {
  final List<T> items;
  final String? selectedValue;
  final String Function(T item) itemValue;
  final String Function(T item) itemLabel;
  final String? Function(T item)? itemSubtitle;
  final bool Function(T item, String normalizedQuery)? searchMatcher;
  final String title;
  final String searchHintText;
  final String emptyText;
  final void Function(T item) onSelect;
  final VoidCallback onClose;

  const _SearchablePickerDialog({
    required this.items,
    required this.selectedValue,
    required this.itemValue,
    required this.itemLabel,
    required this.itemSubtitle,
    required this.searchMatcher,
    required this.title,
    required this.searchHintText,
    required this.emptyText,
    required this.onSelect,
    required this.onClose,
  });

  @override
  State<_SearchablePickerDialog<T>> createState() =>
      _SearchablePickerDialogState<T>();
}

class _SearchablePickerDialogState<T> extends State<_SearchablePickerDialog<T>> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<T> _filteredItems() {
    final normalized = _query.trim().toLowerCase();
    if (normalized.isEmpty) return widget.items;
    return widget.items.where((item) {
      final matcher = widget.searchMatcher;
      if (matcher != null) return matcher(item, normalized);
      final label = widget.itemLabel(item).toLowerCase();
      final subtitle = (widget.itemSubtitle?.call(item) ?? '').toLowerCase();
      return label.contains(normalized) || subtitle.contains(normalized);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredItems();

    return Dialog(
      backgroundColor: AppColors.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 540),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.search, color: AppColors.gold, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.gold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: widget.onClose,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                autofocus: true,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontFamily: 'Cairo',
                ),
                decoration: InputDecoration(
                  hintText: widget.searchHintText,
                  hintStyle: const TextStyle(
                    color: AppColors.textSecondary,
                    fontFamily: 'Cairo',
                    fontSize: 13,
                  ),
                  prefixIcon: const Icon(Icons.search, color: AppColors.gold),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(
                            Icons.clear,
                            color: AppColors.textSecondary,
                            size: 18,
                          ),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        ),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: AppColors.gold, width: 2),
                  ),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 8),
              Text(
                'النتائج: ${filtered.length} من ${widget.items.length}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontFamily: 'Cairo',
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          widget.emptyText,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) =>
                            const Divider(color: AppColors.divider, height: 1),
                        itemBuilder: (_, index) {
                          final item = filtered[index];
                          final value = widget.itemValue(item);
                          final isSelected = value == widget.selectedValue;
                          final subtitle = widget.itemSubtitle?.call(item);

                          return ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            selected: isSelected,
                            selectedTileColor:
                                AppColors.gold.withValues(alpha: 0.12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            title: Text(
                              widget.itemLabel(item),
                              style: TextStyle(
                                color: isSelected
                                    ? AppColors.gold
                                    : AppColors.textPrimary,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                fontFamily: 'Cairo',
                                fontSize: 13,
                              ),
                            ),
                            subtitle: subtitle == null || subtitle.isEmpty
                                ? null
                                : Text(
                                    subtitle,
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontFamily: 'Cairo',
                                      fontSize: 11,
                                    ),
                                  ),
                            trailing: isSelected
                                ? const Icon(
                                    Icons.check_circle,
                                    color: AppColors.gold,
                                    size: 18,
                                  )
                                : null,
                            onTap: () => widget.onSelect(item),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
