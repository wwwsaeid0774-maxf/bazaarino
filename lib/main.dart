import 'dart:async';
import 'dart:io';

import 'package:image_picker/image_picker.dart';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const brand = Color(0xFF16A085);
const ink = Color(0xFF243238);
const supabaseUrl = 'https://zodqhbufcpralbjkdmwu.supabase.co';
const supabaseAnonKey = 'sb_publishable_ZJvHz7f9tn3ZEQrTlVwOhQ_QVotywpp';
final messengerKey = GlobalKey<ScaffoldMessengerState>();

// خطاهای موقت شبکه و TLS را بدون غیرفعال‌کردن اعتبارسنجی گواهی دوباره امتحان می‌کند.
Future<T> _withNetworkRetry<T>(Future<T> Function() action) async {
  Object? lastError;
  for (var attempt = 0; attempt < 3; attempt++) {
    try {
      return await action().timeout(const Duration(seconds: 25));
    } on HandshakeException catch (e) {
      lastError = e;
    } on SocketException catch (e) {
      lastError = e;
    } on TimeoutException catch (e) {
      lastError = e;
    }
    if (attempt < 2) {
      await Future<void>.delayed(Duration(seconds: 2 * (attempt + 1)));
    }
  }
  throw lastError ?? Exception('Network request failed');
}

String _friendlyNetworkError(Object error) {
  final value = error.toString().toLowerCase();
  if (error is HandshakeException || value.contains('handshakeexception') || value.contains('handshake')) {
    return 'اتصال امن به سرور Supabase برقرار نشد. اینترنت را عوض کنید یا VPN مطمئن را روشن کنید و دوباره بزنید. گواهی امنیتی برنامه غیرفعال نشده است.';
  }
  if (error is SocketException || value.contains('socketexception')) {
    return 'سرور در دسترس نیست. اتصال اینترنت یا VPN را بررسی کنید و دوباره تلاش کنید.';
  }
  if (error is TimeoutException || value.contains('timeout')) {
    return 'پاسخ سرور دیر رسید. اینترنت را بررسی کنید و دوباره تلاش کنید.';
  }
  return 'ثبت آگهی انجام نشد: $error';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  runApp(const BazaarinoApp());
}

class BazaarinoApp extends StatelessWidget {
  const BazaarinoApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'بازارینو',
    scaffoldMessengerKey: messengerKey,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: brand),
      scaffoldBackgroundColor: const Color(0xFFF6F8F8),
      appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: ink, elevation: 0),
    ),
    home: const HomePage(),
  );
}

class Ad {
  final String id, title, description, price, city, category, createdAt;
  final String? imageUrl;
  const Ad({required this.id, required this.title, required this.description, required this.price, required this.city, required this.category, required this.createdAt, this.imageUrl});
  factory Ad.fromMap(Map<String, dynamic> row) => Ad(
    id: row['id'].toString(),
    title: (row['title'] ?? '').toString(),
    description: (row['description'] ?? '').toString(),
    price: (row['price'] ?? 'توافقی').toString(),
    city: (row['city'] ?? '').toString(),
    category: (row['category'] ?? '').toString(),
    createdAt: (row['created_at'] ?? '').toString(),
    imageUrl: row['image_url']?.toString(),
  );
}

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
  bool loading = true;
  String? loadError;
  List<Ad> ads = [];
  final Set<String> favorites = {};
  final db = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _loadAds();
  }

  Future<void> _loadAds() async {
    if (mounted) setState(() { loading = true; loadError = null; });
    try {
      final rows = await _withNetworkRetry(() => db.from('listings').select('id,title,description,price,category,city,status,created_at,image_url').eq('status', 'approved').order('created_at', ascending: false));
      if (!mounted) return;
      setState(() { ads = (rows as List).map((e) => Ad.fromMap(Map<String, dynamic>.from(e))).toList(); loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { loading = false; loadError = e.toString(); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_home(), _favorites(), const Center(child: Text('گفتگوها به‌زودی فعال می‌شوند.')), _profile()];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Row(children: [
          const Icon(Icons.storefront_rounded, color: brand, size: 27),
          const SizedBox(width: 8),
          const Text('بازارینو', style: TextStyle(fontWeight: FontWeight.w900, color: ink)),
          const Spacer(),
          const Icon(Icons.location_on_outlined),
          const SizedBox(width: 4),
          const Text('همه شهرها', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ])),
        body: pages[tab],
        floatingActionButton: tab == 0 ? FloatingActionButton.extended(
          backgroundColor: brand, foregroundColor: Colors.white,
          onPressed: () { if (mounted) _newAd(); }, icon: const Icon(Icons.add), label: const Text('ثبت آگهی'),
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
      ('${a.title} ${a.city} ${a.category}'.toLowerCase().contains(query.toLowerCase()))
    ).toList();
    return RefreshIndicator(onRefresh: _loadAds, child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 90), children: [
      TextField(
        textDirection: TextDirection.rtl,
        onChanged: (v) => setState(() => query = v),
        decoration: InputDecoration(hintText: 'جستجو در آگهی‌ها', prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
      ),
      const SizedBox(height: 18),
      const Text('دسته‌بندی‌ها', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      SizedBox(height: 92, child: ListView(scrollDirection: Axis.horizontal, children: [_categoryChip('همه', '✨'), ...categories.map((c) => _categoryChip(c.$1, c.$2))])),
      const SizedBox(height: 18),
      Row(children: [const Text('آگهی‌های تأییدشده', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)), const Spacer(), Text('${visible.length} آگهی', style: const TextStyle(color: Colors.grey))]),
      const SizedBox(height: 10),
      if (loading) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
      else if (loadError != null) Column(children: [Text('دریافت آگهی‌ها ناموفق بود: $loadError', textAlign: TextAlign.center), TextButton(onPressed: _loadAds, child: const Text('تلاش دوباره'))])
      else if (visible.isEmpty) const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('هنوز آگهی تأییدشده‌ای ثبت نشده است. اولین آگهی را ثبت کنید.')))
      else ...visible.map(_adTile),
    ]));
  }

  Widget _categoryChip(String name, String emoji) {
    final active = category == name;
    return GestureDetector(onTap: () => setState(() => category = name), child: Container(
      width: 76, margin: const EdgeInsets.only(left: 9),
      decoration: BoxDecoration(color: active ? const Color(0xFFDDF3EE) : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: active ? brand : Colors.transparent)),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(emoji, style: const TextStyle(fontSize: 26)), const SizedBox(height: 5), Text(name, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600))]),
    ));
  }

  Widget _adTile(Ad ad) {
    final saved = favorites.contains(ad.id);
    final emoji = categories.where((c) => c.$1 == ad.category).map((c) => c.$2).firstOrNull ?? '📦';
    return Card(color: Colors.white, elevation: 0, margin: const EdgeInsets.only(bottom: 10), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(borderRadius: BorderRadius.circular(16), onTap: () => _detail(ad), child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(12), child: Container(width: 84, height: 84, color: const Color(0xFFE6F2EF), child: ad.imageUrl != null && ad.imageUrl!.isNotEmpty ? Image.network(ad.imageUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Center(child: Text(emoji, style: const TextStyle(fontSize: 38)))) : Center(child: Text(emoji, style: const TextStyle(fontSize: 38))))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ad.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 8), Text(ad.price == 'توافقی' ? ad.price : '${ad.price} تومان', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6), Text(ad.city, style: const TextStyle(color: Colors.grey, fontSize: 11)),
        ])),
        IconButton(onPressed: () => setState(() => saved ? favorites.remove(ad.id) : favorites.add(ad.id)), icon: Icon(saved ? Icons.favorite : Icons.favorite_border, color: saved ? Colors.red : Colors.grey)),
      ]))));
  }

  Widget _favorites() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('آگهی‌های نشان‌شده', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
    const SizedBox(height: 14), ...ads.where((a) => favorites.contains(a.id)).map(_adTile),
    if (favorites.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('هنوز آگهی‌ای نشان نکرده‌اید.'))),
  ]);

  Widget _profile() => ListView(padding: const EdgeInsets.all(18), children: const [
    CircleAvatar(radius: 38, backgroundColor: Color(0xFFDDF3EE), child: Icon(Icons.person, size: 42, color: brand)),
    SizedBox(height: 12), Center(child: Text('حساب کاربری بازارینو', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
    SizedBox(height: 20), Card(color: Colors.white, elevation: 0, child: ListTile(leading: Icon(Icons.verified_user_outlined, color: brand), title: Text('آگهی‌ها پس از تأیید مدیر منتشر می‌شوند.'))),
  ]);

  void _detail(Ad ad) => showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => Directionality(textDirection: TextDirection.rtl, child: Padding(padding: const EdgeInsets.all(22), child: Wrap(children: [
    Text(ad.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
    const SizedBox(height: 12), Text(ad.price == 'توافقی' ? ad.price : '${ad.price} تومان', style: const TextStyle(fontWeight: FontWeight.bold, color: brand, fontSize: 17)),
    const SizedBox(height: 8), Text('${ad.category} • ${ad.city}'),
    const SizedBox(height: 14), Text(ad.description.isEmpty ? 'توضیحی ثبت نشده است.' : ad.description),
    const SizedBox(height: 22), SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('بستن'))),
  ]))));

  String _digits(String value) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    var out = value.replaceAll(',', '').replaceAll('٬', '').replaceAll(' ', '');
    for (var i = 0; i < 10; i++) { out = out.replaceAll(fa[i], '$i').replaceAll(ar[i], '$i'); }
    return out;
  }

  void _newAd() {
    final title = TextEditingController(), description = TextEditingController(), price = TextEditingController(), city = TextEditingController();
    XFile? selectedImage;
    String selected = 'خانه';
    bool saving = false;
    String? formMessage;
    showModalBottomSheet(context: context, isScrollControlled: true, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(padding: EdgeInsets.fromLTRB(20, 22, 20, MediaQuery.of(ctx).viewInsets.bottom + 22),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('ثبت آگهی جدید', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8), const Text('آگهی پس از بررسی مدیر در بازارینو نمایش داده می‌شود.', style: TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 14),
          TextField(controller: title, decoration: const InputDecoration(labelText: 'عنوان آگهی *', border: OutlineInputBorder())),
          const SizedBox(height: 10), TextField(controller: description, maxLines: 3, decoration: const InputDecoration(labelText: 'توضیحات آگهی', border: OutlineInputBorder())),
          const SizedBox(height: 10), TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'قیمت به تومان (خالی = توافقی)', border: OutlineInputBorder())),
          const SizedBox(height: 10), TextField(controller: city, decoration: const InputDecoration(labelText: 'شهر *', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          StatefulBuilder(builder: (imageCtx, imageRefresh) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            OutlinedButton.icon(onPressed: saving ? null : () async { final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 78, maxWidth: 1600); if (picked != null) imageRefresh(() => selectedImage = picked); }, icon: const Icon(Icons.photo_library_outlined), label: Text(selectedImage == null ? 'انتخاب عکس آگهی' : 'عکس انتخاب شد؛ تغییر عکس')),
            if (selectedImage != null) Padding(padding: const EdgeInsets.only(top: 8), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.file(File(selectedImage!.path), height: 130, width: double.infinity, fit: BoxFit.cover))),
          ])),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(value: selected, decoration: const InputDecoration(labelText: 'دسته‌بندی'), items: categories.map((c) => DropdownMenuItem(value: c.$1, child: Text(c.$1))).toList(), onChanged: (v) => refresh(() => selected = v ?? 'خانه')),
          const SizedBox(height: 16),
          if (formMessage != null) ...[
            Container(width: double.infinity, padding: const EdgeInsets.all(12), margin: const EdgeInsets.only(bottom: 10), decoration: BoxDecoration(color: saving ? const Color(0xFFE6F2EF) : const Color(0xFFFFF1E8), borderRadius: BorderRadius.circular(10)), child: Text(formMessage!, style: TextStyle(color: saving ? brand : Colors.deepOrange, fontSize: 13))),
          ],
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: saving ? null : () async {
              if (title.text.trim().isEmpty || city.text.trim().isEmpty) { refresh(() => formMessage = 'لطفاً عنوان آگهی و شهر را وارد کنید.'); return; }
              final rawPrice = _digits(price.text);
              if (rawPrice.isNotEmpty && num.tryParse(rawPrice) == null) { refresh(() => formMessage = 'قیمت را فقط با عدد وارد کنید.'); return; }
              refresh(() { saving = true; formMessage = 'در حال ارسال آگهی به سرور…'; });
              try {
                String? uploadedImageUrl;
                if (selectedImage != null) {
                  final ext = selectedImage!.name.contains('.') ? selectedImage!.name.split('.').last.toLowerCase() : 'jpg';
                  final path = 'ads/${DateTime.now().microsecondsSinceEpoch}.$ext';
                  await _withNetworkRetry(() => db.storage.from('ad-images').upload(path, File(selectedImage!.path), fileOptions: const FileOptions(upsert: false)));
                  uploadedImageUrl = db.storage.from('ad-images').getPublicUrl(path);
                }
                await _withNetworkRetry(() => db.from('listings').insert({
                  'title': title.text.trim(),
                  'description': description.text.trim(),
                  'price': rawPrice.isEmpty ? null : num.parse(rawPrice),
                  'category': selected,
                  'city': city.text.trim(),
                  'status': 'pending',
                  'image_url': uploadedImageUrl,
                }));
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) messengerKey.currentState?.showSnackBar(const SnackBar(behavior: SnackBarBehavior.floating, duration: Duration(seconds: 5), content: Text('آگهی ثبت شد و برای تأیید مدیر ارسال گردید.')));
              } catch (e) {
                final friendly = _friendlyNetworkError(e);
                refresh(() { saving = false; formMessage = friendly; });
                messengerKey.currentState?.showSnackBar(SnackBar(behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 12), content: Text(friendly), action: SnackBarAction(label: 'باشه', onPressed: () {})));
              }
            },
            child: Text(saving ? 'در حال ثبت…' : 'ارسال برای بررسی'),
          )),
        ])),
      ),
    )));
  }
}