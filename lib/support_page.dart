import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _supportBrand = Color(0xFF16A085);

class SupportPage extends StatefulWidget {
  const SupportPage({super.key});
  @override
  State<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends State<SupportPage> {
  final _db = Supabase.instance.client;
  final _name = TextEditingController();
  final _contact = TextEditingController();
  final _subject = TextEditingController();
  final _message = TextEditingController();
  final _reply = TextEditingController();
  String? _token;
  Map<String, dynamic>? _ticket;
  List<dynamic> _messages = [];
  bool _loading = true, _busy = false;
  String? _error;

  @override
  void initState() { super.initState(); _restore(); }

  @override
  void dispose() {
    _name.dispose(); _contact.dispose(); _subject.dispose();
    _message.dispose(); _reply.dispose(); super.dispose();
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _token = prefs.getString('bazaarino_support_token');
      if (_token != null && _token!.isNotEmpty) {
        await _loadTicket();
      } else if (mounted) {
        setState(() { _loading = false; });
      }
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = 'بازیابی درخواست ناموفق بود: $e'; });
    }
  }

  Future<void> _loadTicket() async {
    if (_token == null) return;
    try {
      final raw = await _db.rpc('support_get_ticket', params: {'p_access_token': _token});
      final data = Map<String, dynamic>.from(raw as Map);
      if (!mounted) return;
      setState(() {
        _ticket = Map<String, dynamic>.from(data['ticket'] as Map);
        _messages = List<dynamic>.from(data['messages'] as List);
        _loading = false; _error = null;
      });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = 'دریافت پیام‌ها ناموفق بود: $e'; });
    }
  }

  Future<void> _openTicket() async {
    if (_name.text.trim().length < 2 || _contact.text.trim().length < 3 ||
        _subject.text.trim().length < 3 || _message.text.trim().isEmpty) {
      setState(() { _error = 'نام، راه ارتباطی، موضوع و متن پیام را کامل کنید.'; });
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      final raw = await _db.rpc('support_open_ticket', params: {
        'p_name': _name.text.trim(), 'p_contact': _contact.text.trim(),
        'p_subject': _subject.text.trim(), 'p_body': _message.text.trim(),
      });
      final result = Map<String, dynamic>.from(raw as Map);
      _token = result['access_token'].toString();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('bazaarino_support_token', _token!);
      _message.clear();
      await _loadTicket();
    } catch (e) {
      if (mounted) setState(() { _error = 'ثبت درخواست ناموفق بود: $e'; });
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  Future<void> _sendReply() async {
    if (_reply.text.trim().isEmpty || _token == null) return;
    setState(() { _busy = true; _error = null; });
    try {
      await _db.rpc('support_send_message', params: {
        'p_access_token': _token, 'p_body': _reply.text.trim(),
      });
      _reply.clear();
      await _loadTicket();
    } catch (e) {
      if (mounted) setState(() { _error = 'ارسال پیام ناموفق بود: $e'; });
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  Future<void> _newRequest() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('bazaarino_support_token');
    if (mounted) setState(() {
      _token = null; _ticket = null; _messages = []; _error = null;
    });
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: _loading ? const Center(child: CircularProgressIndicator())
      : RefreshIndicator(onRefresh: _loadTicket, child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('پشتیبانی بازارینو', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          const Text('بدون نیاز به ثبت‌نام، درخواست خود را ثبت کنید و پاسخ پشتیبانی را همین‌جا ببینید.',
            style: TextStyle(color: Colors.grey, height: 1.7)),
          if (_error != null) Container(
            margin: const EdgeInsets.symmetric(vertical: 10), padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFFFEEEE), borderRadius: BorderRadius.circular(10)),
            child: Text(_error!, style: const TextStyle(color: Colors.red))),
          if (_ticket == null) ..._requestForm() else ..._conversation(),
        ],
      )),
  );

  List<Widget> _requestForm() => [
    const SizedBox(height: 18),
    _field(_name, 'نام شما'),
    _field(_contact, 'شماره تماس یا ایمیل برای پیگیری'),
    _field(_subject, 'موضوع درخواست'),
    _field(_message, 'شرح مشکل یا درخواست', maxLines: 5),
    const SizedBox(height: 12),
    FilledButton.icon(onPressed: _busy ? null : _openTicket, icon: const Icon(Icons.send),
      label: Text(_busy ? 'در حال ارسال…' : 'ثبت درخواست پشتیبانی')),
  ];

  List<Widget> _conversation() {
    final closed = _ticket?['status'] == 'closed';
    return [
      const SizedBox(height: 12),
      Card(child: ListTile(
        leading: const Icon(Icons.confirmation_number_outlined, color: _supportBrand),
        title: Text(_ticket?['subject']?.toString() ?? 'درخواست پشتیبانی'),
        subtitle: Text('وضعیت: ${closed ? 'بسته‌شده' : 'در انتظار پاسخ'}'),
        trailing: TextButton(onPressed: _loadTicket, child: const Text('به‌روزرسانی')),
      )),
      ..._messages.map((raw) {
        final m = Map<String, dynamic>.from(raw as Map);
        final admin = m['sender_role'] == 'admin';
        return Align(
          alignment: admin ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 320),
            margin: const EdgeInsets.symmetric(vertical: 5), padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: admin ? const Color(0xFFE4F4EF) : Colors.white,
              borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(admin ? 'پشتیبانی بازارینو' : 'شما',
                style: const TextStyle(fontWeight: FontWeight.bold, color: _supportBrand)),
              const SizedBox(height: 5), Text(m['body']?.toString() ?? ''),
            ]),
          ),
        );
      }),
      if (!closed) ...[
        const SizedBox(height: 10),
        TextField(controller: _reply, maxLines: 3,
          decoration: const InputDecoration(labelText: 'پیام جدید', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        FilledButton.icon(onPressed: _busy ? null : _sendReply, icon: const Icon(Icons.send),
          label: Text(_busy ? 'در حال ارسال…' : 'ارسال پیام')),
      ] else
        const Padding(padding: EdgeInsets.all(12),
          child: Text('این درخواست بسته شده است. برای پیگیری جدید، درخواست تازه ثبت کنید.')),
      TextButton.icon(onPressed: _newRequest, icon: const Icon(Icons.add),
        label: const Text('ثبت درخواست جدید')),
    ];
  }

  Widget _field(TextEditingController controller, String label, {int maxLines = 1}) =>
    Padding(padding: const EdgeInsets.only(bottom: 10),
      child: TextField(controller: controller, maxLines: maxLines,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder())));
}
