import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const App());

class Dhikr {
  final String text;
  final int target; // 0 = تسبيح حر
  final bool custom;
  const Dhikr(this.text, this.target, [this.custom = false]);
  Map<String, dynamic> toJson() => {'t': text, 'n': target};
}

const defaults = <Dhikr>[
  Dhikr('تسبيح حر', 0),
  Dhikr('سبحان الله', 33),
  Dhikr('الحمد لله', 33),
  Dhikr('الله أكبر', 34),
  Dhikr('لا إله إلا الله', 100),
  Dhikr('أستغفر الله', 100),
  Dhikr('سبحان الله وبحمده', 100),
  Dhikr('سبحان الله العظيم', 100),
  Dhikr('لا حول ولا قوة إلا بالله', 100),
  Dhikr('اللهم صلِّ وسلم على نبينا محمد', 100),
];

class App extends StatelessWidget {
  const App({super.key});
  ThemeData _theme(Brightness b) => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF0F766E), brightness: b),
      );
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'سبحة',
        themeMode: ThemeMode.system,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        builder: (c, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const Home(),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  SharedPreferences? _p;
  bool loading = true;
  List<Dhikr> custom = [];
  int sel = 1;
  Map<String, int> counts = {};
  Map<String, int> rounds = {};
  int total = 0;
  bool haptic = true;

  List<Dhikr> get items => [...defaults, ...custom];
  Dhikr get cur => items[sel.clamp(0, items.length - 1)];
  int get count => counts[cur.text] ?? 0;
  int get round => rounds[cur.text] ?? 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _p = p;
      final cs = p.getString('custom');
      if (cs != null) {
        custom = (jsonDecode(cs) as List)
            .map((e) => Dhikr(e['t'] as String, e['n'] as int, true))
            .toList();
      }
      sel = p.getInt('sel') ?? 1;
      final c = p.getString('counts');
      if (c != null) {
        counts = (jsonDecode(c) as Map).map((k, v) => MapEntry(k as String, v as int));
      }
      final r = p.getString('rounds');
      if (r != null) {
        rounds = (jsonDecode(r) as Map).map((k, v) => MapEntry(k as String, v as int));
      }
      total = p.getInt('total') ?? 0;
      haptic = p.getBool('haptic') ?? true;
      if (sel >= items.length) sel = 1;
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> _save() async {
    final p = _p;
    if (p == null) return;
    try {
      await p.setString('custom', jsonEncode(custom.map((e) => e.toJson()).toList()));
      await p.setInt('sel', sel);
      await p.setString('counts', jsonEncode(counts));
      await p.setString('rounds', jsonEncode(rounds));
      await p.setInt('total', total);
      await p.setBool('haptic', haptic);
    } catch (_) {}
  }

  void _tap() {
    final d = cur;
    final c = count + 1;
    total++;
    if (d.target > 0 && c >= d.target) {
      counts[d.text] = 0;
      rounds[d.text] = round + 1;
      if (haptic) {
        HapticFeedback.heavyImpact();
        Future.delayed(const Duration(milliseconds: 150), HapticFeedback.heavyImpact);
      }
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
            content: Text('أتممت ${d.target} من «${d.text}» 🌿'),
            duration: const Duration(seconds: 2)));
    } else {
      counts[d.text] = c;
      if (haptic) HapticFeedback.lightImpact();
    }
    setState(() {});
    _save();
  }

  void _undo() {
    if (count > 0) {
      counts[cur.text] = count - 1;
      if (total > 0) total--;
      if (haptic) HapticFeedback.selectionClick();
      setState(() {});
      _save();
    }
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تصفير العداد'),
        content: Text('تصفير عداد «${cur.text}» وعدد دوراته؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('تصفير')),
        ],
      ),
    );
    if (ok == true) {
      counts[cur.text] = 0;
      rounds[cur.text] = 0;
      setState(() {});
      _save();
    }
  }

  Future<void> _add() async {
    final t = TextEditingController();
    final n = TextEditingController(text: '100');
    final res = await showDialog<Dhikr>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('إضافة ذكر'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: t,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'نص الذكر')),
          const SizedBox(height: 12),
          TextField(
              controller: n,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                  labelText: 'العدد المستهدف (0 = حر)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final s = t.text.trim();
              if (s.isEmpty) return;
              final v = int.tryParse(n.text) ?? 0;
              Navigator.pop(c, Dhikr(s, v, true));
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
    t.dispose();
    n.dispose();
    if (res == null) return;
    if (items.any((e) => e.text == res.text)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('هذا الذكر موجود مسبقًا')));
      }
      return;
    }
    setState(() {
      custom.add(res);
      sel = items.length - 1;
    });
    _save();
  }

  void _pick() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(builder: (c, setS) {
        final list = items;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.75),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: list.length,
                  itemBuilder: (c, i) {
                    final d = list[i];
                    return ListTile(
                      selected: i == sel,
                      leading: Icon(i == sel ? Icons.radio_button_checked : Icons.radio_button_off),
                      title: Text(d.text),
                      subtitle: Text(d.target == 0 ? 'حر' : '${d.target} مرة'),
                      trailing: d.custom
                          ? IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () {
                                final wasSel = sel;
                                setState(() {
                                  custom.removeWhere((e) => e.text == d.text);
                                  counts.remove(d.text);
                                  rounds.remove(d.text);
                                  if (wasSel >= items.length || wasSel >= i) {
                                    sel = (wasSel > 1 ? wasSel - 1 : 1).clamp(0, items.length - 1);
                                  }
                                });
                                setS(() {});
                                _save();
                              })
                          : null,
                      onTap: () {
                        setState(() => sel = i);
                        _save();
                        Navigator.pop(c);
                      },
                    );
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.add),
                title: const Text('إضافة ذكر جديد'),
                onTap: () {
                  Navigator.pop(c);
                  _add();
                },
              ),
            ]),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final cs = Theme.of(context).colorScheme;
    final d = cur;
    final progress = d.target > 0 ? count / d.target : 0.0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('سبحة'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: haptic ? 'إيقاف الاهتزاز' : 'تشغيل الاهتزاز',
            icon: Icon(haptic ? Icons.vibration : Icons.mobile_off),
            onPressed: () {
              setState(() => haptic = !haptic);
              _save();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final size = (box.maxWidth < box.maxHeight ? box.maxWidth : box.maxHeight * 0.5) * 0.78;
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 8),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: _pick,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(
                          child: Text(d.text,
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.bold, color: cs.primary)),
                        ),
                        const Icon(Icons.arrow_drop_down),
                      ]),
                    ),
                  ),
                  Text(d.target == 0 ? 'تسبيح حر' : 'الهدف: ${d.target}'),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: size,
                    height: size,
                    child: Stack(alignment: Alignment.center, children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: d.target > 0 ? progress : 0,
                          strokeWidth: 10,
                          backgroundColor: cs.surfaceContainerHighest,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Material(
                          color: cs.primaryContainer,
                          shape: const CircleBorder(),
                          elevation: 3,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _tap,
                            child: Center(
                              child: Text('$count',
                                  style: TextStyle(
                                      fontSize: size * 0.28,
                                      fontWeight: FontWeight.bold,
                                      color: cs.onPrimaryContainer)),
                            ),
                          ),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    _stat('الدورات', '$round'),
                    const SizedBox(width: 12),
                    _stat('الإجمالي', '$total'),
                  ]),
                  const SizedBox(height: 16),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    OutlinedButton.icon(
                        onPressed: count > 0 ? _undo : null,
                        icon: const Icon(Icons.undo),
                        label: const Text('تراجع')),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                        onPressed: (count > 0 || round > 0) ? _reset : null,
                        icon: const Icon(Icons.restart_alt),
                        label: const Text('تصفير')),
                  ]),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _stat(String label, String v) => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: Column(children: [
            Text(v, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            Text(label),
          ]),
        ),
      );
}
