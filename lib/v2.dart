import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'main.dart';

String hlKey(List a) => '$warsh:${a[0]}:${a[2]}';
bool marked(List a) => (sp.getStringList('hl') ?? []).contains(hlKey(a));

void ayahMenu(BuildContext c, List a, VoidCallback refresh, VoidCallback tafsir) {
  showModalBottomSheet(context: c, builder: (s) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text('سورة ${a[1]} · الآية ${a[2]}')),
        ListTile(leading: const Icon(Icons.menu_book), title: const Text('التفسير'), onTap: () { Navigator.pop(s); tafsir(); }),
        ListTile(leading: const Icon(Icons.highlight), title: Text(marked(a) ? 'إزالة التظليل' : 'تظليل الآية'), onTap: () async {
          Navigator.pop(s);
          final l = sp.getStringList('hl') ?? [];
          l.contains(hlKey(a)) ? l.remove(hlKey(a)) : l.add(hlKey(a));
          await sp.setStringList('hl', l);
          refresh();
        }),
        ListTile(leading: const Icon(Icons.note_add), title: const Text('حفظ مع ملاحظة'),
            onTap: () { Navigator.pop(s); fav(c, '${a[5]}\nسورة ${a[1]} (${a[2]})'); }),
        ListTile(leading: const Icon(Icons.play_arrow), title: Text(warsh ? 'استماع للسورة' : 'استماع من هذه الآية'),
            onTap: () { Navigator.pop(s); open(c, Audio(a[0], '${a[1]}', from: warsh ? 1 : a[2])); }),
      ])));
}

/// صفحة حفص بأسطر مصحف المدينة (15 سطراً)
class HafsPage extends StatefulWidget {
  final int number;
  final List q;
  final void Function(List) tafsir;
  const HafsPage(this.number, this.q, this.tafsir, {super.key});
  @override
  State<HafsPage> createState() => _HafsPage();
}

class _HafsPage extends State<HafsPage> {
  late final ayat = {for (final a in widget.q) '${a[0]}:${a[2]}': a as List};
  final taps = <String, TapGestureRecognizer>{};
  @override
  void dispose() {
    for (final t in taps.values) { t.dispose(); }
    super.dispose();
  }

  TapGestureRecognizer tap(String k) => taps[k] ??= TapGestureRecognizer()
    ..onTap = () => ayahMenu(context, ayat[k]!, () => setState(() {}), () => widget.tafsir(ayat[k]!));

  @override
  Widget build(BuildContext context) => loader(asset('lines'), (all) {
        final lines = all[widget.number - 1] as List;
        const style = TextStyle(fontFamily: 'Hafs', fontSize: 60);
        return Container(
            margin: const EdgeInsets.all(8), padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(border: Border.all(color: gold, width: 2), borderRadius: BorderRadius.circular(8)),
            child: Column(children: [
              Text('صفحة ${widget.number}', style: const TextStyle(color: gold)),
              for (final l in lines)
                Expanded(child: Center(child: FittedBox(child: l is String
                    ? Text(l, style: style.copyWith(color: gold))
                    : Text.rich(TextSpan(children: [
                        for (final s in l as List)
                          TextSpan(text: '${s[1]} ', recognizer: tap(s[0]),
                              style: marked(ayat[s[0]]!) ? TextStyle(backgroundColor: gold.withAlpha(90)) : null),
                      ]), style: style, maxLines: 1)))),
              if (lines.length < 15) Spacer(flex: 15 - lines.length),
            ]));
      });
}

class QuranIndex extends StatelessWidget {
  final List q;
  const QuranIndex(this.q, {super.key});
  @override
  Widget build(BuildContext context) => loader(asset('quarters'), (refs) {
        final ayat = {for (final a in q) '${a[0]}:${a[2]}': a};
        final juz = <int, List>{};
        for (final a in q) { juz.putIfAbsent(a[4], () => a); }
        // حفص: من بيانات الأرباع؛ ورش: من علامات ۞ في نص المصحف
        final quarters = warsh
            ? q.where((a) => '${a[5]}'.contains('۞')).toList()
            : [for (final r in refs) ayat['${r[0]}:${r[1]}']!];
        Widget list(List items, String Function(int) title) => ListView.builder(itemCount: items.length, itemBuilder: (_, i) => ListTile(
              title: Text(title(i)),
              subtitle: Text('سورة ${items[i][1]} (${items[i][2]}) · صفحة ${items[i][3]}'),
              onTap: () => open(context, Mushaf(q, items[i][3]))));
        return DefaultTabController(length: 3, child: Scaffold(
            appBar: AppBar(title: const Text('الفهرس'), bottom: const TabBar(tabs: [Tab(text: 'الأجزاء'), Tab(text: 'الأحزاب'), Tab(text: 'الأرباع')])),
            body: TabBarView(children: [
              list(juz.values.toList(), (i) => 'الجزء ${i + 1}'),
              list(warsh ? [] : [for (var i = 0; i < quarters.length; i += 4) quarters[i]], (i) => 'الحزب ${i + 1}'),
              list(quarters, (i) => warsh ? 'علامة ۞ رقم ${i + 1}' : 'الحزب ${i ~/ 4 + 1} · الربع ${i % 4 + 1}'),
            ])));
      });
}

class Sharh extends StatefulWidget {
  const Sharh({super.key});
  @override
  State<Sharh> createState() => _Sharh();
}

class _Sharh extends State<Sharh> {
  String q = '';
  @override
  Widget build(BuildContext context) => page('أحاديث مشروحة', loader(asset('sharh'), (all) {
        final l = (all as List).where((h) => q.isEmpty || norm(h[0]).contains(q)).toList();
        return Column(children: [
          TextField(decoration: const InputDecoration(hintText: 'بحث', prefixIcon: Icon(Icons.search)), onSubmitted: (v) => setState(() => q = norm(v))),
          Expanded(child: ListView.builder(itemCount: l.length, itemBuilder: (c, i) {
            final h = l[i];
            return card(c, h[0], '${h[1]} · ${h[2]}', () => open(c, page('شرح الحديث', ListView(padding: const EdgeInsets.all(8), children: [
                  card(c, h[0], '${h[1]} · ${h[2]}'),
                  for (final s in {'الشرح': h[3], 'معاني الكلمات': h[4], 'الفوائد': h[5], 'المراجع': h[6]}.entries)
                    if ('${s.value}'.isNotEmpty) card(c, '${s.key}\n${s.value}', 'المصدر: موسوعة الأحاديث النبوية HadeethEnc.com'),
                ]))));
          })),
        ]);
      }));
}
