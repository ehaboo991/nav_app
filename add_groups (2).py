"""شغّله من مجلد المشروع: python add_groups.py"""
import pathlib
import sys

hits = [p for p in pathlib.Path('lib').rglob('*.dart')
        if 'class IndoorMapScreen extends' in p.read_text(encoding='utf-8')]
if len(hits) != 1:
    sys.exit('ما لقيت ملف الشاشة')
path = hits[0]
code = path.read_text(encoding='utf-8')
if '_browse' in code or '_grouped()' in code:
    sys.exit('في تعديلات مضافة من قبل. رجّع الملف لنسخته قبلها أو ابعتلي إياه.')

BUTTON = """_floorTabs(map),"""
SWAP = """  void _swap() {"""
STATE = """class _NodePickerSheetState extends"""
for mark in (BUTTON, SWAP, STATE):
    if code.count(mark) != 1:
        sys.exit(f'ما تعدّل إشي، السطر مش موجود: {mark}')

BROWSE = """  Future<IndoorNode?> _choose(String title) =>
      showModalBottomSheet<IndoorNode>(
        context: context,
        isScrollControlled: true,
        backgroundColor: _surface,
        builder: (_) => Directionality(
          textDirection: TextDirection.rtl,
          child: _NodePickerSheet(
              map: _map!, title: title, titleColor: _title, subColor: _sub),
        ),
      );

  Future<void> _browse() async {
    final place = await _choose('أماكن الكلية');
    if (place == null || !mounted) return;
    final name = displayName(_map!, place);
    final goThere = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: _surface,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.flag_rounded, color: _goalRed),
              title: Text('روح إلى $name من…', style: TextStyle(color: _title)),
              onTap: () => Navigator.pop(ctx, true),
            ),
            ListTile(
              leading:
                  const Icon(Icons.trip_origin_rounded, color: _startGreen),
              title: Text('انطلق من $name إلى…',
                  style: TextStyle(color: _title)),
              onTap: () => Navigator.pop(ctx, false),
            ),
          ]),
        ),
      ),
    );
    if (goThere == null || !mounted) return;
    final other = await _choose(goThere ? 'من وين بتبلش؟' : 'وين رايح؟');
    if (other == null || !mounted) return;
    _start = goThere ? other : place;
    _goal = goThere ? place : other;
    _recompute();
  }

"""

SHEET = """class _NodePickerSheetState extends State<_NodePickerSheet> {
  String _q = '';

  static const _groups = {
    'entrance': 'المداخل',
    'room': 'القاعات',
    'lab': 'المختبرات',
    'office': 'المكاتب',
    'service': 'الحمامات والخدمات',
  };

  Widget _place(IndoorNode n) => ListTile(
        leading: Icon(iconForNode(n), color: widget.titleColor),
        title: Text(displayName(widget.map, n),
            style: TextStyle(color: widget.titleColor)),
        subtitle: Text(widget.map.floor(n.floor).name,
            style: TextStyle(color: widget.subColor)),
        onTap: () => Navigator.pop(context, n),
      );

  List<Widget> _grouped() {
    final all = widget.map.destinations;
    return [
      for (final f in widget.map.floors)
        ExpansionTile(
          title: Text(f.name,
              style: TextStyle(
                  color: widget.titleColor, fontWeight: FontWeight.w800)),
          children: [
            for (final g in _groups.entries)
              if (all.any((n) => n.floor == f.level && n.type == g.key))
                ExpansionTile(
                  tilePadding:
                      const EdgeInsetsDirectional.only(start: 32, end: 16),
                  title: Text(
                      '${g.value} (${all.where((n) => n.floor == f.level && n.type == g.key).length})',
                      style: TextStyle(color: widget.titleColor)),
                  children: [
                    for (final n in all)
                      if (n.floor == f.level && n.type == g.key) _place(n),
                  ],
                ),
          ],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            const SizedBox(height: 14),
            Text(widget.title,
                style: TextStyle(
                    color: widget.titleColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                onChanged: (v) => setState(() => _q = v),
                decoration: InputDecoration(
                  hintText: 'دوّر: 203 ، مختبر 4 ، مكتب…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                children: _q.trim().isEmpty
                    ? _grouped()
                    : widget.map.search(_q).map(_place).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
"""

path.with_suffix('.dart.bak2').write_text(code, encoding='utf-8')
code = code.replace(BUTTON, """TextButton.icon(
          onPressed: _browse,
          icon: Icon(Icons.category_rounded, color: _title),
          label: Text('تصفّح أماكن الكلية', style: TextStyle(color: _title)),
        ),
        _floorTabs(map),""")
code = code.replace(SWAP, BROWSE + SWAP)
code = code[:code.index(STATE)] + SHEET
path.write_text(code, encoding='utf-8')
print('تم التعديل:', path)
