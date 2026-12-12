import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'v2.dart';

late SharedPreferences sp;
late String dir;
final ui = ValueNotifier(0);
final player = AudioPlayer();
final cache = <String, dynamic>{};
Future<dynamic> asset(String n) async => cache[n] ??= jsonDecode(await rootBundle.loadString('assets/$n.json'));
bool get warsh => sp.getBool('warsh') ?? true;
double get size => sp.getDouble('size') ?? 24;
List<String> get favs => sp.getStringList('favs') ?? [];
String norm(String s) => s.replaceAll(RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '').replaceAll(RegExp('[أإآٱ]'), 'ا');
const gold = Color(0xFFC6A352);
const books = {'bukhari': 'صحيح البخاري', 'muslim': 'صحيح مسلم', 'abudawud': 'سنن أبي داود', 'tirmidhi': 'جامع الترمذي', 'nasai': 'سنن النسائي', 'ibnmajah': 'سنن ابن ماجه', 'malik': 'موطأ مالك', 'nawawi': 'الأربعون النووية', 'riyad': 'رياض الصالحين', 'ahmed': 'مسند أحمد (جزئي)'};

void open(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));
Widget page(String t, Widget body, [List<Widget>? actions]) => Scaffold(appBar: AppBar(title: Text(t), actions: actions), body: SafeArea(child: body));
Widget loader(Future f, Widget Function(dynamic) b) => FutureBuilder(future: f, builder: (_, s) => s.hasError
    ? Center(child: Text('تعذّر فتح البيانات: ${s.error}'))
    : s.hasData ? b(s.data) : const Center(child: CircularProgressIndicator()));

Future<void> fav(BuildContext c, String text) async {
  final note = TextEditingController();
  final ok = await showDialog<bool>(context: c, builder: (d) => AlertDialog(
      title: const Text('حفظ في المفضلة'),
      content: TextField(controller: note, decoration: const InputDecoration(labelText: 'ملاحظة أو مجموعة (اختياري)')),
      actions: [FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('حفظ'))]));
  if (ok == true) await sp.setStringList('favs', [note.text.isEmpty ? text : '【${note.text}】\n$text', ...favs]);
}

Widget card(BuildContext c, String text, [String sub = '', VoidCallback? tap]) => Card(child: InkWell(onTap: tap, child: Padding(
    padding: const EdgeInsets.all(14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(text, style: TextStyle(fontFamily: 'Amiri', fontSize: size - 4, height: 1.8)),
      if (sub.isNotEmpty) Text(sub, style: const TextStyle(color: gold)),
      Align(alignment: AlignmentDirectional.centerEnd, child: IconButton(icon: const Icon(Icons.bookmark_add_outlined), onPressed: () => fav(c, '$text\n$sub'))),
    ]))));

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(androidNotificationChannelId: 'noor.audio', androidNotificationChannelName: 'التلاوة', androidNotificationOngoing: true);
  sp = await SharedPreferences.getInstance();
  dir = (await getApplicationSupportDirectory()).path;
  runApp(ValueListenableBuilder(valueListenable: ui, builder: (_, __, ___) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: theme(sp.getBool('dark') ?? false),
      home: const Home())));
}

ThemeData theme(bool d) => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B6B4F), brightness: d ? Brightness.dark : Brightness.light),
    scaffoldBackgroundColor: d ? const Color(0xFF0A100E) : const Color(0xFFFBF8EE));

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _Home();
}

class _Home extends State<Home> {
  int tab = 0;
  @override
  Widget build(BuildContext c) => Scaffold(
      appBar: AppBar(title: const Text('نور الإسلام'), actions: [
        IconButton(icon: const Icon(Icons.search), onPressed: () => open(c, const Search())),
        IconButton(icon: const Icon(Icons.brightness_6), onPressed: () async { await sp.setBool('dark', !(sp.getBool('dark') ?? false)); ui.value++; }),
      ]),
      body: SafeArea(child: [quran, hadith, azkar, saved][tab](c)),
      bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (i) => setState(() => tab = i), destinations: const [
        NavigationDestination(icon: Icon(Icons.menu_book), label: 'القرآن'),
        NavigationDestination(icon: Icon(Icons.format_quote), label: 'الحديث'),
        NavigationDestination(icon: Icon(Icons.spa), label: 'الأذكار'),
        NavigationDestination(icon: Icon(Icons.bookmark), label: 'المفضلة'),
      ]));

  Widget quran(BuildContext c) => loader(asset(warsh ? 'warsh' : 'hafs'), (q) {
        final suras = <int, List>{};
        for (final a in q) { suras.putIfAbsent(a[0], () => a); }
        Future<void> go(int p) async { open(c, Mushaf(q, p)); }
        return ListView(children: [
          Padding(padding: const EdgeInsets.all(12), child: SegmentedButton<bool>(
              segments: const [ButtonSegment(value: true, label: Text('ورش عن نافع')), ButtonSegment(value: false, label: Text('حفص عن عاصم'))],
              selected: {warsh},
              onSelectionChanged: (v) async { await sp.setBool('warsh', v.first); setState(() {}); })),
          ListTile(leading: const Icon(Icons.auto_stories, color: gold), title: const Text('متابعة القراءة'), onTap: () => go(sp.getInt('page$warsh') ?? 1)),
          ListTile(leading: const Icon(Icons.pin), title: const Text('الانتقال إلى صفحة'),
              trailing: SizedBox(width: 80, child: TextField(keyboardType: TextInputType.number, onSubmitted: (v) => go(int.tryParse(v) ?? 1)))),
          ListTile(leading: const Icon(Icons.format_list_numbered), title: const Text('الأجزاء والأحزاب والأرباع'), onTap: () => open(c, QuranIndex(q))),
          for (final a in suras.values)
            ListTile(leading: CircleAvatar(child: Text('${a[0]}')), title: Text('سورة ${a[1]}'), subtitle: Text('صفحة ${a[3]} · الجزء ${a[4]}'), onTap: () => go(a[3])),
        ]);
      });

  Widget hadith(BuildContext c) => ListView(children: [
        ListTile(leading: const Icon(Icons.school, color: gold), title: const Text('أحاديث مشروحة'), onTap: () => open(c, const Sharh())),
        for (final b in books.entries) ListTile(leading: const Icon(Icons.book, color: gold), title: Text(b.value), onTap: () => open(c, Hadiths(b.key)))
      ]);

  Widget azkar(BuildContext c) => loader(asset('azkar'), (z) => ListView(children: [
        ListTile(leading: const Icon(Icons.touch_app, color: gold), title: const Text('السبحة الإلكترونية'), onTap: () => open(c, const Tasbih())),
        for (final k in {for (final r in z) '${r[0]}'})
          ListTile(title: Text(k), onTap: () => open(c, page(k, ListView(children: [for (final r in z) if (r[0] == k) Zikr(r)])))),
      ]));

  Widget saved(BuildContext c) => ListView(children: [
        if (favs.isEmpty) const ListTile(title: Text('لا توجد عناصر محفوظة بعد')),
        for (final f in favs)
          Card(child: ListTile(title: Text(f), trailing: IconButton(icon: const Icon(Icons.delete_outline),
              onPressed: () async { await sp.setStringList('favs', favs..remove(f)); setState(() {}); }))),
      ]);
}

class Mushaf extends StatefulWidget {
  final List q;
  final int start;
  const Mushaf(this.q, this.start, {super.key});
  @override
  State<Mushaf> createState() => _Mushaf();
}

class _Mushaf extends State<Mushaf> {
  late final pages = <int, List>{for (final a in widget.q) a[3]: []}..forEach((p, l) => l.addAll(widget.q.where((a) => a[3] == p)));
  late final ctl = PageController(initialPage: (widget.start - 1).clamp(0, pages.length - 1));

  void tafsir(List a) => open(context, page('${a[1]} · ${a[2]}', loader(asset('tafsir'), (t) => ListView(padding: const EdgeInsets.all(8), children: [
        card(context, a[5], 'سورة ${a[1]}'),
        // ترقيم التفسير على العدّ الكوفي (حفص)، لذا تُعرض السورة كاملة في ورش
        if (!warsh) card(context, t['${a[0]}:${a[2]}'] ?? 'لا يتوفر تفسير', 'التفسير الميسر، مجمع الملك فهد')
        else ...[
          const Text('التفسير الميسر، مرقّم على رواية حفص'),
          for (var i = 1; t['${a[0]}:$i'] != null; i++) card(context, t['${a[0]}:$i'], 'الآية $i'),
        ],
      ]))));

  @override
  Widget build(BuildContext c) => page(warsh ? 'مصحف ورش' : 'مصحف حفص', PageView.builder(
          controller: ctl,
          itemCount: pages.length,
          onPageChanged: (i) => sp.setInt('page$warsh', i + 1),
          itemBuilder: (_, i) {
            if (!warsh) return HafsPage(i + 1, widget.q, tafsir);
            final l = pages[i + 1] ?? [];
            return Container(
                margin: const EdgeInsets.all(8), padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(border: Border.all(color: gold, width: 2), borderRadius: BorderRadius.circular(8)),
                child: SingleChildScrollView(child: Column(children: [
                  Text('الجزء ${l.isEmpty ? '' : l.first[4]} · صفحة ${i + 1}', style: const TextStyle(color: gold)),
                  Wrap(alignment: WrapAlignment.center, children: [
                    for (final a in l) ...[
                      if (a[2] == 1) Container(width: double.infinity, alignment: Alignment.center, color: gold.withAlpha(50),
                          child: Text('سورة ${a[1]}', style: const TextStyle(fontFamily: 'Amiri', fontSize: 24))),
                      InkWell(onTap: () => ayahMenu(context, a, () => setState(() {}), () => tafsir(a)),
                          child: Text(a[5], textAlign: TextAlign.justify, style: TextStyle(backgroundColor: marked(a) ? gold.withAlpha(90) : null, fontFamily: warsh ? 'Warsh' : 'Hafs', fontSize: size, height: 2))),
                    ]
                  ]),
                ])));
          }), [
        IconButton(icon: const Icon(Icons.headphones), tooltip: 'استماع', onPressed: () {
          final l = pages[(ctl.page?.round() ?? 0) + 1]!;
          open(c, Audio(l.first[0], '${l.first[1]}'));
        }),
        IconButton(icon: const Icon(Icons.text_increase), onPressed: () async { await sp.setDouble('size', size >= 36 ? 18 : size + 3); setState(() {}); }),
      ]);
}

const readers = {
  false: {'مشاري العفاسي 128': 'Alafasy_128kbps', 'مشاري العفاسي 64': 'Alafasy_64kbps', 'الحصري': 'Husary_128kbps', 'المنشاوي': 'Minshawy_Murattal_128kbps', 'عبد الباسط': 'Abdul_Basit_Murattal_192kbps'},
  true: {'إبراهيم الدوسري': 'warsh/warsh_ibrahim_aldosary_128kbps', 'ياسين الجزائري': 'warsh/warsh_yassin_al_jazaery_64kbps', 'عبد الباسط': 'warsh/warsh_Abdul_Basit_128kbps'},
};

class Audio extends StatefulWidget {
  final int sura;
  final String name;
  final int from;
  const Audio(this.sura, this.name, {this.from = 0, super.key});
  @override
  State<Audio> createState() => _Audio();
}

class _Audio extends State<Audio> {
  String reader = readers[warsh]!.values.first;
  String msg = '';
  int from = 1, to = 286, times = 1;
  int count = 286;
  List<int> order = [];

  @override
  void initState() {
    super.initState();
    asset('hafs').then((h) {
      if (!mounted) return;
      setState(() {
        count = (h as List).where((a) => a[0] == widget.sura).length;
        to = count;
        from = widget.from.clamp(1, count);
      });
    });
  }
  List hafs = [];
  bool busy = false;
  String id(int a) => '${'${widget.sura}'.padLeft(3, '0')}${'$a'.padLeft(3, '0')}';
  File file(int a) => File('$dir/$reader/${id(a)}.mp3');

  Future<void> start({bool download = false}) async {
    setState(() { busy = true; msg = ''; });
    try {
      hafs = (await asset('hafs') as List).where((a) => a[0] == widget.sura).toList();
      if (download) {
        final http = HttpClient()..connectionTimeout = const Duration(seconds: 20);
        for (var a = 1; a <= hafs.length; a++) {
          final f = file(a);
          if (f.existsSync()) continue;
          final res = await (await http.getUrl(Uri.parse('https://everyayah.com/data/$reader/${id(a)}.mp3'))).close();
          if (res.statusCode != 200) throw 'HTTP ${res.statusCode}';
          await f.parent.create(recursive: true);
          await res.pipe(File('${f.path}.part').openWrite());
          await File('${f.path}.part').rename(f.path);
          if (mounted) setState(() => msg = 'تنزيل $a / ${hafs.length}');
        }
        http.close();
        msg = 'السورة متاحة دون إنترنت';
      } else {
        final end = to.clamp(1, hafs.length);
        order = [for (var a = from.clamp(1, end); a <= end; a++) for (var k = 0; k < times; k++) a];
        await player.setAudioSources([
          for (final a in order)
            AudioSource.uri(file(a).existsSync() ? file(a).uri : Uri.parse('https://everyayah.com/data/$reader/${id(a)}.mp3'),
                tag: MediaItem(id: '$reader/${id(a)}', title: 'سورة ${widget.name} · $a'))
        ], initialIndex: widget.from == 0 && from == 1 && times == 1 ? (sp.getInt('au${widget.sura}') ?? 0).clamp(0, order.length - 1) : 0);
        player.play();
      }
    } catch (e) {
      msg = 'تعذّر التشغيل أو التنزيل، تحقق من الإنترنت: $e';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext c) => page('تلاوة ${widget.name}', ListView(padding: const EdgeInsets.all(16), children: [
        DropdownButton<String>(isExpanded: true, value: reader,
            items: [for (final r in readers[warsh]!.entries) DropdownMenuItem(value: r.value, child: Text(r.key))],
            onChanged: busy ? null : (v) => setState(() => reader = v!)),
        Wrap(spacing: 16, children: [
          for (final f in [('من', from, (int v) => from = v), ('إلى', to, (int v) => to = v)])
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text('${f.$1} الآية '),
              DropdownButton<int>(value: f.$2.clamp(1, count), items: [for (var i = 1; i <= count; i++) DropdownMenuItem(value: i, child: Text('$i'))],
                  onChanged: (v) => setState(() { f.$3(v!); if (to < from) to = from; })),
            ]),
          DropdownButton<int>(value: times, items: [for (final n in [1, 2, 3, 5, 10]) DropdownMenuItem(value: n, child: Text('كل آية $n×'))],
              onChanged: (v) => setState(() => times = v!)),
        ]),
        FilledButton.icon(onPressed: busy ? null : start, icon: const Icon(Icons.play_arrow), label: const Text('تشغيل')),
        TextButton.icon(onPressed: busy ? null : () => start(download: true), icon: const Icon(Icons.download), label: const Text('تنزيل السورة')),
        Text(msg),
        StreamBuilder(stream: player.currentIndexStream, builder: (_, s) {
          final i = s.data;
          if (i == null || i >= order.length) return const SizedBox();
          sp.setInt('au${widget.sura}', i);
          return warsh ? Text('المقطع ${order[i]}') : card(c, hafs[order[i] - 1][5], 'الآية ${order[i]}');
        }),
        StreamBuilder(stream: player.playerStateStream, builder: (_, __) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(icon: const Icon(Icons.skip_previous), onPressed: player.seekToPrevious),
          IconButton.filled(icon: Icon(player.playing ? Icons.pause : Icons.play_arrow), onPressed: () => player.playing ? player.pause() : player.play()),
          IconButton(icon: const Icon(Icons.skip_next), onPressed: player.seekToNext),
        ])),
        Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
          for (final m in {LoopMode.off: 'بلا تكرار', LoopMode.one: 'تكرار الآية', LoopMode.all: 'تكرار المحدد'}.entries)
            ChoiceChip(label: Text(m.value), selected: player.loopMode == m.key, onSelected: (_) async { await player.setLoopMode(m.key); setState(() {}); }),
          for (final v in [0.75, 1.0, 1.25, 1.5])
            ChoiceChip(label: Text('${v}x'), selected: player.speed == v, onSelected: (_) async { await player.setSpeed(v); setState(() {}); }),
        ]),
      ]));
}

class Hadiths extends StatefulWidget {
  final String book;
  const Hadiths(this.book, {super.key});
  @override
  State<Hadiths> createState() => _Hadiths();
}

class _Hadiths extends State<Hadiths> {
  String grade = 'الكل', q = '';
  @override
  Widget build(BuildContext c) => page(books[widget.book]!, loader(asset('h_${widget.book}'), (all) {
        final l = (all as List).where((h) => (grade == 'الكل' || h[2] == grade) && (q.isEmpty || norm(h[1]).contains(q))).toList();
        return Column(children: [
          TextField(decoration: const InputDecoration(hintText: 'بحث في الكتاب', prefixIcon: Icon(Icons.search)), onSubmitted: (v) => setState(() => q = norm(v))),
          DropdownButton<String>(value: grade,
              items: [for (final g in ['الكل', 'صحيح', 'حسن', 'ضعيف', 'ضعيف جداً', 'موضوع', 'مختلف فيه', 'غير مصنف']) DropdownMenuItem(value: g, child: Text(g))],
              onChanged: (v) => setState(() => grade = v!)),
          Expanded(child: ListView.builder(itemCount: l.length, itemBuilder: (_, i) => card(c, l[i][1], '${books[widget.book]} ${l[i][0]} · ${l[i][2]}\n${l[i][3]}'))),
        ]);
      }));
}

class Zikr extends StatefulWidget {
  final List r;
  const Zikr(this.r, {super.key});
  @override
  State<Zikr> createState() => _Zikr();
}

class _Zikr extends State<Zikr> {
  int n = 0;
  @override
  Widget build(BuildContext c) {
    final r = widget.r;
    final max = int.tryParse('${r[3]}') ?? 1;
    String s(int i) => '${r[i] ?? ''}';
    return card(c, s(1), '${[s(2), s(4)].where((e) => e.isNotEmpty).join('\n')}\nالتكرار: $n / $max (اضغط للعدّ)',
        () => setState(() => n = n < max ? n + 1 : 0));
  }
}

class Tasbih extends StatefulWidget {
  const Tasbih({super.key});
  @override
  State<Tasbih> createState() => _Tasbih();
}

class _Tasbih extends State<Tasbih> {
  Future<void> store(int v) async { await sp.setInt('tasbih', v); setState(() {}); }
  @override
  Widget build(BuildContext c) {
    final n = sp.getInt('tasbih') ?? 0;
    return page('السبحة', Center(child: FilledButton(
        style: FilledButton.styleFrom(shape: const CircleBorder(), padding: const EdgeInsets.all(80)),
        onPressed: () { HapticFeedback.lightImpact(); store(n + 1); },
        child: Text('$n', style: const TextStyle(fontSize: 48)))), [IconButton(icon: const Icon(Icons.restart_alt), onPressed: () => store(0))]);
  }
}

class Search extends StatefulWidget {
  const Search({super.key});
  @override
  State<Search> createState() => _Search();
}

class _Search extends State<Search> {
  Future<List<List<String>>>? res;
  Future<List<List<String>>> find(String v) async {
    final q = norm(v.trim());
    final out = <List<String>>[];
    if (q.length < 2) return out;
    bool hit(String t) => norm(t).contains(q);
    for (final a in await asset(warsh ? 'warsh' : 'hafs')) {
      if (hit(a[6] == '' ? a[5] : a[6])) out.add([a[5], 'سورة ${a[1]} (${a[2]}) صفحة ${a[3]}']);
    }
    for (final h in await asset('sharh')) {
      if (hit(h[0]) || hit(h[3])) out.add(['${h[0]}\n${h[3]}', 'شرح HadeethEnc · ${h[1]} · ${h[2]}']);
    }
    final t = await asset('tafsir');
    for (final e in t.entries) {
      if (hit(e.value)) out.add([e.value, 'التفسير الميسر ${e.key}']);
    }
    for (final r in await asset('azkar')) {
      if (hit('${r[1]}')) out.add(['${r[1]}', '${r[0]}']);
    }
    for (final b in books.entries) {
      for (final h in await asset('h_${b.key}')) {
        if (out.length >= 300) return out;
        if (hit(h[1])) out.add([h[1], '${b.value} ${h[0]} · ${h[2]}']);
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext c) => page('البحث الشامل', Column(children: [
        TextField(autofocus: true, decoration: const InputDecoration(hintText: 'كلمة أو عبارة'), onSubmitted: (v) => setState(() => res = find(v))),
        if (res != null) Expanded(child: loader(res!, (l) => l.isEmpty
            ? const Center(child: Text('لا توجد نتائج'))
            : ListView.builder(itemCount: l.length, itemBuilder: (_, i) => card(c, l[i][0], l[i][1])))),
      ]));
}
