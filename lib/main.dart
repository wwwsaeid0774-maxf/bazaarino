import 'package:flutter/material.dart';

void main() => runApp(const BazaarinoApp());

const brand = Color(0xFF16A085);
const ink = Color(0xFF243238);

class BazaarinoApp extends StatelessWidget {
  const BazaarinoApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'بازارینو',
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      colorScheme: ColorScheme.fromSeed(seedColor: brand),
      scaffoldBackgroundColor: const Color(0xFFF6F8F8),
      appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: ink, elevation: 0),
    ),
    home: const HomePage(),
  );
}

class Ad {
  final String title, price, location, category, emoji, time;
  final Color tint;
  const Ad(this.title, this.price, this.location, this.category, this.emoji, this.time, this.tint);
}

const sampleAds = <Ad>[
  Ad('سمند EF7 مدل ۱۳۹۹', '۴۸۰٬۰۰۰٬۰۰۰ تومان', 'شیراز، معالی‌آباد', 'خودرو', '🚘', 'لحظاتی پیش', Color(0xFFE6F2EF)),
  Ad('آپارتمان ۸۵ متری، دو خواب', '۳٬۸۰۰٬۰۰۰٬۰۰۰ تومان', 'شیراز، فرهنگ‌شهر', 'املاک', '🏠', '۲ ساعت پیش', Color(0xFFF5EDE4)),
  Ad('گوشی سامسونگ A54', '۱۲٬۵۰۰٬۰۰۰ تومان', 'شیراز، عفیف‌آباد', 'موبایل', '📱', 'امروز', Color(0xFFEAEAF5)),
  Ad('یخچال فریزر تمیز', '۲۱٬۰۰۰٬۰۰۰ تومان', 'شیراز، صدرا', 'خانه', '🧊', 'دیروز', Color(0xFFE8F1F6)),
  Ad('میز ناهارخوری ۶ نفره', '۸٬۰۰۰٬۰۰۰ تومان', 'شیراز، قصرالدشت', 'خانه', '🪑', 'دیروز', Color(0xFFF3EDE7)),
  Ad('موتورسیکلت کم‌کارکرد', '۷۵٬۰۰۰٬۰۰۰ تومان', 'شیراز، زرگری', 'خودرو', '🏍️', '۳ روز پیش', Color(0xFFF4ECEC)),
];

const categories = [
  ('خودرو', '🚘'), ('املاک', '🏠'), ('موبایل', '📱'), ('خانه', '🛋️'),
  ('خدمات', '🧰'), ('استخدام', '💼'), ('وسایل شخصی', '👕'), ('سرگرمی', '🎮'),
];

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  String query = '';
  String category = 'همه';
  final List<Ad> ads = [...sampleAds];
  final Set<String> favorites = {};

  @override
  Widget build(BuildContext context) {
    final pages = [
      _home(),
      _favorites(),
      const Center(child: Text('گفتگوها پس از اتصال سرویس پیام‌رسان فعال می‌شوند.')),
      _profile(),
    ];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Row(children: [
            const Icon(Icons.storefront_rounded, color: brand, size: 27),
            const SizedBox(width: 8),
            const Text('بازارینو', style: TextStyle(fontWeight: FontWeight.w900, color: ink)),
            const Spacer(),
            IconButton(onPressed: () {}, icon: const Icon(Icons.location_on_outlined)),
            const Text('شیراز', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ]),
        ),
        body: pages[tab],
        floatingActionButton: tab == 0 ? FloatingActionButton.extended(
          backgroundColor: brand, foregroundColor: Colors.white,
          onPressed: _newAd, icon: const Icon(Icons.add), label: const Text('ثبت آگهی'),
        ) : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (v) => setState(() => tab = v),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'آگهی‌ها'),
            NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: 'نشان‌شده'),
            NavigationDestination(icon: Icon(Icons.chat_bubble_outline), label: 'گفتگو'),
            NavigationDestination(icon: Icon(Icons.person_outline), label: 'حساب من'),
          ],
        ),
      ),
    );
  }

  Widget _home() {
    final visible = ads.where((a) =>
      (category == 'همه' || a.category == category) &&
      ('${a.title} ${a.location} ${a.category}'.toLowerCase().contains(query.toLowerCase()))
    ).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 90), children: [
      TextField(
        textDirection: TextDirection.rtl,
        onChanged: (v) => setState(() => query = v),
        decoration: InputDecoration(
          hintText: 'جستجو در آگهی‌های شیراز',
          prefixIcon: const Icon(Icons.search),
          filled: true, fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        ),
      ),
      const SizedBox(height: 18),
      const Text('دسته‌بندی‌ها', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      SizedBox(height: 92, child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _categoryChip('همه', '✨'),
          ...categories.map((c) => _categoryChip(c.$1, c.$2)),
        ],
      )),
      const SizedBox(height: 18),
      Row(children: [
        const Text('تازه‌ترین آگهی‌ها', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const Spacer(), Text('${visible.length} آگهی', style: const TextStyle(color: Colors.grey)),
      ]),
      const SizedBox(height: 10),
      if (visible.isEmpty)
        const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('آگهی‌ای پیدا نشد.')))
      else
        ...visible.map(_adTile),
    ]);
  }

  Widget _categoryChip(String name, String emoji) {
    final active = category == name;
    return GestureDetector(
      onTap: () => setState(() => category = name),
      child: Container(
        width: 76, margin: const EdgeInsets.only(left: 9),
        decoration: BoxDecoration(color: active ? const Color(0xFFDDF3EE) : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: active ? brand : Colors.transparent)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(emoji, style: const TextStyle(fontSize: 26)),
          const SizedBox(height: 5), Text(name, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  Widget _adTile(Ad ad) {
    final saved = favorites.contains(ad.title);
    return Card(
      color: Colors.white, elevation: 0, margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _detail(ad),
        child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
          Container(width: 94, height: 94, decoration: BoxDecoration(color: ad.tint, borderRadius: BorderRadius.circular(12)), child: Center(child: Text(ad.emoji, style: const TextStyle(fontSize: 42)))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ad.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 9), Text(ad.price, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 7), Text('${ad.location} • ${ad.time}', style: const TextStyle(color: Colors.grey, fontSize: 10)),
          ])),
          IconButton(onPressed: () => setState(() => saved ? favorites.remove(ad.title) : favorites.add(ad.title)), icon: Icon(saved ? Icons.favorite : Icons.favorite_border, color: saved ? Colors.red : Colors.grey)),
        ])),
      ),
    );
  }

  Widget _favorites() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('آگهی‌های نشان‌شده', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
    const SizedBox(height: 14),
    ...ads.where((a) => favorites.contains(a.title)).map(_adTile),
    if (favorites.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('هنوز آگهی‌ای نشان نکرده‌اید.'))),
  ]);

  Widget _profile() => ListView(padding: const EdgeInsets.all(18), children: [
    const CircleAvatar(radius: 38, backgroundColor: Color(0xFFDDF3EE), child: Icon(Icons.person, size: 42, color: brand)),
    const SizedBox(height: 12), const Center(child: Text('حساب کاربری بازارینو', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
    const SizedBox(height: 20),
    _profileRow(Icons.person_outline, 'ورود / ثبت‌نام'),
    _profileRow(Icons.list_alt_outlined, 'آگهی‌های من'),
    _profileRow(Icons.support_agent, 'پشتیبانی'),
    _profileRow(Icons.info_outline, 'درباره بازارینو'),
  ]);

  Widget _profileRow(IconData icon, String label) => Card(color: Colors.white, elevation: 0, child: ListTile(leading: Icon(icon, color: brand), title: Text(label), trailing: const Icon(Icons.chevron_left)));

  void _detail(Ad ad) => showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => Directionality(
    textDirection: TextDirection.rtl,
    child: Padding(padding: const EdgeInsets.all(22), child: Wrap(children: [
      Center(child: Text(ad.emoji, style: const TextStyle(fontSize: 72))),
      Text(ad.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12), Text(ad.price, style: const TextStyle(fontWeight: FontWeight.bold, color: brand, fontSize: 17)),
      const SizedBox(height: 8), Text('${ad.location} • ${ad.time}'),
      const SizedBox(height: 18), const Text('توضیحات آگهی در این قسمت نمایش داده می‌شود. برای ارتباط با آگهی‌دهنده، نسخه نهایی به سرویس تماس و گفتگو متصل خواهد شد.'),
      const SizedBox(height: 22), SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('بستن'))),
    ])),
  ));

  void _newAd() {
    final title = TextEditingController(), price = TextEditingController(), location = TextEditingController(text: 'شیراز');
    String selected = 'خانه';
    showModalBottomSheet(context: context, isScrollControlled: true, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 22, 20, MediaQuery.of(ctx).viewInsets.bottom + 22),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('ثبت آگهی جدید', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          TextField(controller: title, decoration: const InputDecoration(labelText: 'عنوان آگهی', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'قیمت (تومان)', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          TextField(controller: location, decoration: const InputDecoration(labelText: 'محل آگهی', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(value: selected, decoration: const InputDecoration(labelText: 'دسته‌بندی'), items: categories.map((c) => DropdownMenuItem(value: c.$1, child: Text(c.$1))).toList(), onChanged: (v) => refresh(() => selected = v ?? 'خانه')),
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: () {
              if (title.text.trim().isEmpty || price.text.trim().isEmpty) return;
              setState(() => ads.insert(0, Ad(title.text.trim(), '${price.text.trim()} تومان', location.text.trim(), selected, '📦', 'همین الان', const Color(0xFFE6F2EF))));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('آگهی به فهرست آزمایشی اضافه شد.')));
            }, child: const Text('ثبت آگهی'),
          )),
        ])),
      ),
    )));
  }
}
