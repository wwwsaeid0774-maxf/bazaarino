import 'dart:async';
import 'dart:io';

import 'package:image_picker/image_picker.dart';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'support_page.dart';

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
  final String id, title, description, price, city, province, category, createdAt;
  final String? imageUrl, sellerId, sellerPhone;
  const Ad({required this.id, required this.title, required this.description, required this.price, required this.city, required this.province, required this.category, required this.createdAt, this.imageUrl, this.sellerId, this.sellerPhone});
  factory Ad.fromMap(Map<String, dynamic> row) => Ad(
    id: row['id'].toString(),
    title: (row['title'] ?? '').toString(),
    description: (row['description'] ?? '').toString(),
    price: (row['price'] ?? 'توافقی').toString(),
    city: (row['city'] ?? '').toString(),
    province: (row['province'] ?? '').toString(),
    category: (row['category'] ?? '').toString(),
    createdAt: (row['created_at'] ?? '').toString(),
    imageUrl: row['image_url']?.toString(),
    sellerId: row['seller_id']?.toString(),
    sellerPhone: row['seller_phone']?.toString(),
  );
}

const iranProvinces = [
  'آذربایجان شرقی','آذربایجان غربی','اردبیل','اصفهان','البرز','ایلام','بوشهر','تهران','چهارمحال و بختیاری','خراسان جنوبی','خراسان رضوی','خراسان شمالی','خوزستان','زنجان','سمنان','سیستان و بلوچستان','فارس','قزوین','قم','کردستان','کرمان','کرمانشاه','کهگیلویه و بویراحمد','گلستان','گیلان','لرستان','مازندران','مرکزی','هرمزگان','همدان','یزد'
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
  String selectedProvince = 'همه ایران';
  String selectedCity = 'همه شهرها';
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
      final rows = await _withNetworkRetry(() => db.from('listings').select('id,title,description,price,category,city,province,status,created_at,image_url,seller_id,seller_phone').eq('status', 'approved').order('created_at', ascending: false));
      if (!mounted) return;
      setState(() { ads = (rows as List).map((e) => Ad.fromMap(Map<String, dynamic>.from(e))).toList(); loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { loading = false; loadError = e.toString(); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_home(), _favorites(), _chatPage(), _profile(), const SupportPage()];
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
          Text(selectedProvince == 'همه ایران' ? selectedCity : '$selectedCity، $selectedProvince', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          InkWell(onTap: _chooseLocation, child: const Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8), child: Icon(Icons.tune, size: 18))),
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
            NavigationDestination(icon: Icon(Icons.support_agent_outlined), label: 'پشتیبانی'),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseLocation() async {
    String province = selectedProvince;
    String city = selectedCity;
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) {
      final cities = ads
          .where((a) => province == 'همه ایران' || a.province == province)
          .map((a) => a.city)
          .where((v) => v.trim().isNotEmpty)
          .toSet()
          .toList()..sort();
      if (city != 'همه شهرها' && !cities.contains(city)) city = 'همه شهرها';
      return Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
        title: const Text('انتخاب محدوده آگهی‌ها'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: province,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'استان'),
            items: [const DropdownMenuItem(value: 'همه ایران', child: Text('همه استان‌ها')),...iranProvinces.map((p) => DropdownMenuItem(value: p, child: Text(p)))],
            onChanged: (v) => refresh(() { province = v ?? 'همه ایران'; city = 'همه شهرها'; }),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: city,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'شهر (از شهرهای دارای آگهی)'),
            items: [const DropdownMenuItem(value: 'همه شهرها', child: Text('همه شهرها')),...cities.map((c) => DropdownMenuItem(value: c, child: Text(c)))],
            onChanged: (v) => refresh(() => city = v ?? 'همه شهرها'),
          ),
          const SizedBox(height: 8),
          const Text('برای انتخاب هر شهر، ابتدا حداقل یک آگهی از آن شهر باید ثبت شده باشد.', style: TextStyle(fontSize: 11, color: Colors.grey)),
        ]),
        actions: [
          TextButton(onPressed: () { refresh(() { province = 'همه ایران'; city = 'همه شهرها'; }); }, child: const Text('همه ایران')),
          FilledButton(onPressed: () { setState(() { selectedProvince = province; selectedCity = city; }); Navigator.pop(ctx); }, child: const Text('اعمال محدوده')),
        ],
      ));
    }));
  }

  Widget _home() {
    final visible = ads.where((a) =>
      (category == 'همه' || a.category == category) &&
      (selectedProvince == 'همه ایران' || a.province == selectedProvince) &&
      (selectedCity == 'همه شهرها' || a.city == selectedCity) &&
      ('${a.title} ${a.city} ${a.province} ${a.category}'.toLowerCase().contains(query.toLowerCase()))
    ).toList();
    return RefreshIndicator(onRefresh: _loadAds, child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 90), children: [
      TextField(
        textDirection: TextDirection.rtl,
        onChanged: (v) => setState(() => query = v),
        decoration: InputDecoration(hintText: 'جستجو در آگهی‌ها', prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(onPressed: _chooseLocation, icon: const Icon(Icons.location_on_outlined), label: Text(selectedProvince == 'همه ایران' ? 'نمایش آگهی‌ها در $selectedCity' : '$selectedCity، $selectedProvince')),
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
      else GridView.count(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.72,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: visible.map(_adTile).toList(),
      ),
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
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: const BorderSide(color: Color(0xFFE9EEEE)),
      ),
      child: InkWell(
        onTap: () => _detail(ad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 6,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: const Color(0xFFEAF2F0),
                    child: ad.imageUrl != null && ad.imageUrl!.isNotEmpty
                        ? Image.network(
                            ad.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Center(child: Text(emoji, style: const TextStyle(fontSize: 42))),
                          )
                        : Center(child: Text(emoji, style: const TextStyle(fontSize: 42))),
                  ),
                  Positioned(
                    top: 3,
                    left: 3,
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.92),
                      shape: const CircleBorder(),
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                        padding: EdgeInsets.zero,
                        onPressed: () => setState(() => saved ? favorites.remove(ad.id) : favorites.add(ad.id)),
                        icon: Icon(saved ? Icons.favorite : Icons.favorite_border, size: 19, color: saved ? Colors.red : ink),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 5,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(9, 8, 9, 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ad.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, height: 1.35)),
                    const Spacer(),
                    Text(ad.price == 'توافقی' ? ad.price : '${ad.price} تومان', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ink)),
                    const SizedBox(height: 4),
                    Row(children: [
                      const Icon(Icons.location_on_outlined, size: 12, color: Colors.grey),
                      const SizedBox(width: 2),
                      Expanded(child: Text(ad.city, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Colors.grey))),
                    ]),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _favorites() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('آگهی‌های نشان‌شده', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
    const SizedBox(height: 14), ...ads.where((a) => favorites.contains(a.id)).map(_adTile),
    if (favorites.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('هنوز آگهی‌ای نشان نکرده‌اید.'))),
  ]);

  Widget _profile() {
    final user = db.auth.currentUser;
    return ListView(padding: const EdgeInsets.all(18), children: [
      const CircleAvatar(radius: 38, backgroundColor: Color(0xFFDDF3EE), child: Icon(Icons.person, size: 42, color: brand)),
      const SizedBox(height: 12),
      Center(child: Text(user?.email ?? 'حساب کاربری بازارینو', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
      const SizedBox(height: 18),
      if (user == null)
        Card(color: Colors.white, child: ListTile(leading: const Icon(Icons.login, color: brand), title: const Text('ورود یا ثبت‌نام'), subtitle: const Text('برای ثبت آگهی و گفت‌وگو وارد شوید.'), onTap: _authDialog))
      else ...[
        Card(color: Colors.white, child: ListTile(leading: const Icon(Icons.verified_user_outlined, color: brand), title: const Text('حساب شما فعال است'), subtitle: Text(user.email ?? ''))),
        Card(color: Colors.white, child: ListTile(leading: const Icon(Icons.phone, color: brand), title: const Text('شماره تماس ثبت‌شده'), subtitle: const Text('شماره در آگهی‌های شما نمایش داده می‌شود.'))),
        FilledButton.tonal(onPressed: () async { await db.auth.signOut(); if (mounted) setState(() {}); }, child: const Text('خروج از حساب')),
      ],
      const Card(color: Colors.white, child: ListTile(leading: Icon(Icons.verified_user_outlined, color: brand), title: Text('آگهی‌ها پس از تأیید مدیر منتشر می‌شوند.'))),
    ]);
  }

  Future<void> _authDialog() async {
    final email = TextEditingController(), password = TextEditingController();
    bool register = false, busy = false;
    String? error;
    await showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(title: Text(register ? 'ثبت‌نام در بازارینو' : 'ورود به بازارینو'), content: SizedBox(width: 340, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'ایمیل')),
        const SizedBox(height: 10),
        TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'رمز عبور (حداقل ۶ کاراکتر)')),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: Colors.red))),
      ])), actions: [
        TextButton(onPressed: busy ? null : () => refresh(() { register = !register; error = null; }), child: Text(register ? 'قبلاً حساب دارم' : 'ساخت حساب جدید')),
        FilledButton(onPressed: busy ? null : () async {
          if (!email.text.contains('@') || password.text.length < 6) { refresh(() => error = 'ایمیل معتبر و رمز حداقل ۶ کاراکتری وارد کنید.'); return; }
          refresh(() { busy = true; error = null; });
          try {
            if (register) {
              final result = await db.auth.signUp(email: email.text.trim(), password: password.text);
              if (result.user != null && result.session == null) { refresh(() { busy = false; error = 'ثبت‌نام انجام شد؛ ایمیل را برای تأیید حساب بررسی کنید، سپس وارد شوید.'; }); return; }
            } else {
              await db.auth.signInWithPassword(email: email.text.trim(), password: password.text);
            }
            if (ctx.mounted) Navigator.pop(ctx);
            if (mounted) setState(() {});
          } catch (e) { refresh(() { busy = false; error = 'ورود/ثبت‌نام ناموفق بود: $e'; }); }
        }, child: Text(busy ? 'لطفاً صبر کنید…' : (register ? 'ثبت‌نام' : 'ورود'))),
      ],
    ))));
    email.dispose(); password.dispose();
  }

  Widget _chatPage() {
    final user = db.auth.currentUser;
    if (user == null) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.chat_bubble_outline, size: 42, color: brand),
      const SizedBox(height: 10), const Text('برای گفت‌وگو ابتدا وارد حساب شوید.'),
      const SizedBox(height: 8), FilledButton(onPressed: _authDialog, child: const Text('ورود / ثبت‌نام')),
    ]));
    return FutureBuilder<List<dynamic>>(
      future: db.from('conversations').select('id,listing_id,buyer_id,seller_id,updated_at').or('buyer_id.eq.${user.id},seller_id.eq.${user.id}').order('updated_at', ascending: false),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('گفت‌وگوها در دسترس نیستند. ابتدا اسکریپت راه‌اندازی بازارینو را در Supabase اجرا کنید.\n${snap.error}', textAlign: TextAlign.center)));
        final items = snap.data ?? [];
        if (items.isEmpty) return const Center(child: Text('هنوز گفت‌وگویی ندارید. برای شروع، یک آگهی را باز کنید.'));
        return ListView(children: items.map((item) => ListTile(leading: const CircleAvatar(child: Icon(Icons.person)), title: Text('گفت‌وگو درباره آگهی ${item['listing_id']}'), subtitle: const Text('برای مشاهده پیام‌ها بزنید'), onTap: () => _chatRoom(item['id'].toString(), item['listing_id'].toString()))).toList());
      },
    );
  }

  Future<void> _chatRoom(String conversationId, String listingId) async {
    final controller = TextEditingController();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => _ChatRoomPage(db: db, conversationId: conversationId, listingId: listingId)));
    if (mounted) setState(() {});
    controller.dispose();
  }

  void _detail(Ad ad) => showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => Directionality(textDirection: TextDirection.rtl, child: Padding(padding: const EdgeInsets.all(22), child: Wrap(children: [
    Text(ad.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
    const SizedBox(height: 12), Text(ad.price == 'توافقی' ? ad.price : '${ad.price} تومان', style: const TextStyle(fontWeight: FontWeight.bold, color: brand, fontSize: 17)),
    const SizedBox(height: 8), Text('${ad.category} • ${ad.city}${ad.province.isNotEmpty ? '، ${ad.province}' : ''}'),
    const SizedBox(height: 14), Text(ad.description.isEmpty ? 'توضیحی ثبت نشده است.' : ad.description),
    const SizedBox(height: 12),
    if (ad.sellerPhone != null && ad.sellerPhone!.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.phone, color: brand), title: const Text('شماره تماس فروشنده'), subtitle: Text(ad.sellerPhone!), onTap: () => messengerKey.currentState?.showSnackBar(const SnackBar(content: Text('شماره تماس را از روی آگهی مشاهده کنید.')))),
    const SizedBox(height: 10),
    if (db.auth.currentUser != null && ad.sellerId != null && ad.sellerId != db.auth.currentUser!.id) SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () async { try { final user = db.auth.currentUser!; final existing = await db.from('conversations').select('id').eq('listing_id', ad.id).eq('buyer_id', user.id).eq('seller_id', ad.sellerId!).maybeSingle(); final row = existing ?? await db.from('conversations').insert({'listing_id': ad.id, 'buyer_id': user.id, 'seller_id': ad.sellerId}).select('id').single(); if (context.mounted) { Navigator.pop(context); await _chatRoom(row['id'].toString(), ad.id); } } catch (e) { messengerKey.currentState?.showSnackBar(SnackBar(content: Text('شروع گفت‌وگو ناموفق بود: $e'))); } }, icon: const Icon(Icons.chat), label: const Text('پیام به فروشنده'))),
    const SizedBox(height: 18), SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('بستن'))),
  ]))));

  String _digits(String value) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    var out = value.replaceAll(',', '').replaceAll('٬', '').replaceAll(' ', '');
    for (var i = 0; i < 10; i++) { out = out.replaceAll(fa[i], '$i').replaceAll(ar[i], '$i'); }
    return out;
  }

  void _newAd() {
    final title = TextEditingController(), description = TextEditingController(), price = TextEditingController(), city = TextEditingController(), phone = TextEditingController();
    String province = iranProvinces.first;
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
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(value: province, isExpanded: true, decoration: const InputDecoration(labelText: 'استان *', border: OutlineInputBorder()), items: iranProvinces.map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(), onChanged: (v) => refresh(() => province = v ?? iranProvinces.first)),
          const SizedBox(height: 10), TextField(controller: city, decoration: const InputDecoration(labelText: 'شهر *', hintText: 'نام شهر را وارد کنید', border: OutlineInputBorder())), 
          const SizedBox(height: 10), TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'شماره تماس فروشنده *', border: OutlineInputBorder())),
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
              if (db.auth.currentUser == null) { refresh(() => formMessage = 'برای ثبت آگهی ابتدا وارد حساب شوید.'); return; }
              if (title.text.trim().isEmpty || city.text.trim().isEmpty || phone.text.trim().isEmpty) { refresh(() => formMessage = 'عنوان، شهر و شماره تماس را وارد کنید.'); return; }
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
                  'province': province,
                  'status': 'pending',
                  'image_url': uploadedImageUrl,
                  'seller_id': db.auth.currentUser!.id,
                  'seller_phone': phone.text.trim(),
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

class _ChatRoomPage extends StatefulWidget {
  final SupabaseClient db;
  final String conversationId, listingId;
  const _ChatRoomPage({required this.db, required this.conversationId, required this.listingId});
  @override
  State<_ChatRoomPage> createState() => _ChatRoomPageState();
}
class _ChatRoomPageState extends State<_ChatRoomPage> {
  final input = TextEditingController();
  bool sending = false;
  Future<List<dynamic>> _messages() => widget.db.from('messages').select('id,sender_id,body,created_at').eq('conversation_id', widget.conversationId).order('created_at');
  Future<void> _send() async {
    final body = input.text.trim(); final user = widget.db.auth.currentUser;
    if (body.isEmpty || user == null || sending) return;
    setState(() => sending = true);
    try {
      await widget.db.from('messages').insert({'conversation_id': widget.conversationId, 'sender_id': user.id, 'body': body});
      input.clear(); if (mounted) setState(() {});
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ارسال پیام ناموفق بود: $e'))); }
    finally { if (mounted) setState(() => sending = false); }
  }
  @override
  void dispose() { input.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('گفت‌وگو')),
    body: Column(children: [
      Expanded(child: FutureBuilder<List<dynamic>>(future: _messages(), builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('خطا در دریافت پیام‌ها: ${snap.error}'));
        final rows = snap.data ?? [];
        if (rows.isEmpty) return const Center(child: Text('اولین پیام را ارسال کنید.'));
        return ListView(padding: const EdgeInsets.all(12), children: rows.map((m) {
          final mine = m['sender_id'] == widget.db.auth.currentUser?.id;
          return Align(alignment: mine ? Alignment.centerLeft : Alignment.centerRight, child: Container(margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.all(12), constraints: const BoxConstraints(maxWidth: 280), decoration: BoxDecoration(color: mine ? const Color(0xFFDDF3EE) : Colors.white, borderRadius: BorderRadius.circular(14)), child: Text(m['body']?.toString() ?? '')));
        }).toList());
      })),
      SafeArea(child: Padding(padding: const EdgeInsets.all(10), child: Row(children: [
        Expanded(child: TextField(controller: input, textDirection: TextDirection.rtl, decoration: const InputDecoration(hintText: 'پیام خود را بنویسید', border: OutlineInputBorder()))),
        const SizedBox(width: 8), IconButton(onPressed: sending ? null : _send, icon: const Icon(Icons.send, color: brand)),
      ]))),
    ]),
  ));
}
