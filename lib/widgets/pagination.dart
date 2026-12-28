import 'dart:math' as math;

import 'package:flutter/material.dart';

class PageNavigator extends StatelessWidget {
  const PageNavigator({
    super.key,
    required this.page,
    required this.total,
    required this.pageSize,
    required this.onPage,
    this.onPageSize,
    this.busy = false,
  });
  final int page, total, pageSize;
  final bool busy;
  final ValueChanged<int> onPage;
  final ValueChanged<int>? onPageSize;
  @override
  Widget build(BuildContext context) {
    final pages = math.max(1, (total / pageSize).ceil());
    final start = total == 0 ? 0 : (page - 1) * pageSize + 1;
    final end = math.min(total, page * pageSize);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE3EAF5)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(
                '$start–$end من $total',
                style: const TextStyle(fontSize: 12),
              ),
              if (onPageSize != null)
                DropdownButton<int>(
                  value: pageSize,
                  underline: const SizedBox(),
                  isDense: true,
                  items: [
                    for (final n in {10, 20, 30, 50, pageSize}.toList()..sort())
                      DropdownMenuItem(
                        value: n,
                        child: Text(
                          '$n في الصفحة',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (n) {
                          if (n != null) onPageSize!(n);
                        },
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'الصفحة الأولى',
                onPressed: busy || page <= 1 ? null : () => onPage(1),
                icon: const Icon(Icons.keyboard_double_arrow_right_rounded),
              ),
              IconButton(
                tooltip: 'الصفحة السابقة',
                onPressed: busy || page <= 1 ? null : () => onPage(page - 1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
              Flexible(
                child: Text(
                  'صفحة $page من $pages',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'الصفحة التالية',
                onPressed: busy || page >= pages
                    ? null
                    : () => onPage(page + 1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              IconButton(
                tooltip: 'الصفحة الأخيرة',
                onPressed: busy || page >= pages ? null : () => onPage(pages),
                icon: const Icon(Icons.keyboard_double_arrow_left_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ManagementTabs extends StatelessWidget {
  const ManagementTabs({
    super.key,
    required this.values,
    required this.selected,
    required this.onChanged,
  });
  final Map<String, String> values;
  final String selected;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final keys = values.keys.toList();
    return DefaultTabController(
      key: ValueKey('$selected/${keys.join(',')}'),
      length: keys.length,
      initialIndex: math.max(0, keys.indexOf(selected)),
      child: TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        dividerHeight: 0,
        labelColor: const Color(0xFF254678),
        unselectedLabelColor: const Color(0xFF77859B),
        labelStyle: const TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: const Color(0xFFE7EEFD),
          borderRadius: BorderRadius.circular(13),
        ),
        onTap: (i) => onChanged(keys[i]),
        tabs: [for (final label in values.values) Tab(text: label)],
      ),
    );
  }
}

class PagedItems<T> extends StatefulWidget {
  const PagedItems({
    super.key,
    required this.items,
    required this.identity,
    required this.builder,
    this.pageSize = 10,
  });
  final List<T> items;
  final String identity;
  final int pageSize;
  final Widget Function(BuildContext, T, int) builder;
  @override
  State<PagedItems<T>> createState() => _PagedItemsState<T>();
}

class _PagedItemsState<T> extends State<PagedItems<T>> {
  int page = 1;
  final first = GlobalKey();
  @override
  void didUpdateWidget(covariant PagedItems<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.identity != widget.identity) page = 1;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (
        var i = (page - 1) * widget.pageSize;
        i < math.min(page * widget.pageSize, widget.items.length);
        i++
      )
        i == (page - 1) * widget.pageSize
            ? KeyedSubtree(
                key: first,
                child: widget.builder(context, widget.items[i], i),
              )
            : widget.builder(context, widget.items[i], i),
      if (widget.items.length > widget.pageSize)
        PageNavigator(
          page: page,
          total: widget.items.length,
          pageSize: widget.pageSize,
          onPage: (p) {
            setState(() => page = p);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final target = first.currentContext;
              if (target != null && target.mounted) {
                Scrollable.ensureVisible(
                  target,
                  alignment: .06,
                  duration: MediaQuery.disableAnimationsOf(target)
                      ? Duration.zero
                      : const Duration(milliseconds: 300),
                );
              }
            });
          },
        ),
    ],
  );
}
