import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';

void main() => runApp(const RemoteApp());

class RemoteApp extends StatelessWidget {
  const RemoteApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'ريموت التلفاز',
    theme: ThemeData.dark(useMaterial3: true).copyWith(
      scaffoldBackgroundColor: const Color(0xff101114),
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xffd8d8d8), brightness: Brightness.dark),
    ),
    home: const RemoteScreen(),
  );
}

class RemoteScreen extends StatefulWidget {
  const RemoteScreen({super.key});
  @override
  State<RemoteScreen> createState() => _RemoteScreenState();
}

class _RemoteScreenState extends State<RemoteScreen> {
  final _ip = TextEditingController();
  WebSocket? _socket;
  bool _connecting = false;
  String _status = 'غير متصل';
  String _tvName = 'Samsung Smart TV';
  String? _token;
  bool get _connected => _socket != null;

  Future<void> _connect() async {
    final host = _ip.text.trim();
    if (host.isEmpty || !RegExp(r'^(\d{1,3}\.){3}\d{1,3}$').hasMatch(host)) {
      _message('أدخل عنوان IP صحيحاً للتلفاز.'); return;
    }
    setState(() { _connecting = true; _status = 'جارٍ الاتصال…'; });
    await _socket?.close(); _socket = null;
    try {
      final name = base64.encode(utf8.encode('Flutter TV Remote'));
      final uri = Uri.parse('wss://$host:8002/api/v2/channels/samsung.remote.control?name=$name${_token == null ? '' : '&token=$_token'}');
      final socket = await WebSocket.connect(uri.toString(),
        customClient: HttpClient()..badCertificateCallback = (cert, host, port) => true,
      ).timeout(const Duration(seconds: 9));
      socket.listen((event) {
        try {
          final data = jsonDecode(event as String);
          final token = data['data']?['token'];
          if (token != null) _token = token.toString();
        } catch (_) {}
      }, onDone: () { if (mounted) setState(() { _socket = null; _status = 'انقطع الاتصال'; }); }, onError: (_) { if (mounted) setState(() { _socket = null; _status = 'تعذر الاتصال'; }); });
      setState(() { _socket = socket; _status = 'متصل بالتلفاز'; });
    } on TimeoutException {
      setState(() => _status = 'انتهت مهلة الاتصال');
      _message('لم يستجب التلفاز. تأكد من الشبكة ومن تفعيل التحكم عبر IP في إعدادات التلفاز.');
    } catch (_) {
      setState(() => _status = 'فشل الاتصال');
      _message('تعذر الاتصال. هذا الإصدار يدعم تلفزيونات Samsung Smart TV المتوافقة مع تحكم الشبكة، وليس جميع التلفزيونات.');
    } finally { if (mounted) setState(() => _connecting = false); }
  }

  void _key(String key) {
    final socket = _socket;
    if (socket == null) { _message('اتصل بالتلفاز أولاً.'); return; }
    try {
      socket.add(jsonEncode({'method': 'ms.remote.control', 'params': {'Cmd': 'Click', 'DataOfCmd': key, 'Option': 'false', 'TypeOfRemote': 'SendRemoteKey'}}));
    } catch (_) { _message('تعذر إرسال الأمر.'); }
  }

  void _message(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text, textAlign: TextAlign.center)));
  @override
  void dispose() { _socket?.close(); _ip.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('ريموت التلفاز', style: TextStyle(fontWeight: FontWeight.bold)), centerTitle: true),
    body: SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(18, 8, 18, 8), child: Column(children: [
        Text(_status, style: TextStyle(color: _connected ? Colors.greenAccent : Colors.white70)),
        const SizedBox(height: 10),
        Row(children: [Expanded(child: TextField(controller: _ip, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(hintText: 'عنوان IP للتلفاز مثل 192.168.1.20', border: OutlineInputBorder(), isDense: true))), const SizedBox(width: 8), FilledButton(onPressed: _connecting ? null : _connect, child: _connecting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('اتصال'))]),
      ])),
      Expanded(child: Center(child: Container(width: 310, margin: const EdgeInsets.symmetric(vertical: 8), padding: const EdgeInsets.fromLTRB(18, 16, 18, 20), decoration: BoxDecoration(color: const Color(0xff202124), borderRadius: BorderRadius.circular(30), border: Border.all(color: Colors.white12), boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 18, offset: Offset(0, 8))]), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [RemoteButton(icon: Icons.power_settings_new, color: Colors.redAccent, onTap: () => _key('KEY_POWER')), const Icon(Icons.circle, size: 8, color: Colors.black)]),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [RemoteButton(icon: Icons.settings, onTap: () => _key('KEY_HOME')), RemoteButton(icon: Icons.mic_none, size: 58, onTap: () => _message('الأوامر الصوتية غير مدعومة في هذا الاتصال.')), RemoteButton(icon: Icons.input, onTap: () => _key('KEY_SOURCE'))]),
        const SizedBox(height: 12),
        Container(width: 220, height: 220, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.black, width: 3), gradient: const RadialGradient(colors: [Color(0xff333438), Color(0xff191a1d)])), child: Stack(alignment: Alignment.center, children: [
          Positioned(top: 4, child: IconButton(onPressed: () => _key('KEY_UP'), icon: const Icon(Icons.keyboard_arrow_up, size: 36))),
          Positioned(bottom: 4, child: IconButton(onPressed: () => _key('KEY_DOWN'), icon: const Icon(Icons.keyboard_arrow_down, size: 36))),
          Positioned(left: 4, child: IconButton(onPressed: () => _key('KEY_LEFT'), icon: const Icon(Icons.keyboard_arrow_left, size: 36))),
          Positioned(right: 4, child: IconButton(onPressed: () => _key('KEY_RIGHT'), icon: const Icon(Icons.keyboard_arrow_right, size: 36))),
          FilledButton(onPressed: () => _key('KEY_ENTER'), style: FilledButton.styleFrom(shape: const CircleBorder(), padding: const EdgeInsets.all(25), backgroundColor: const Color(0xff090a0c)), child: const Text('OK', style: TextStyle(fontWeight: FontWeight.bold))),
        ])),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [RemoteButton(icon: Icons.arrow_back, onTap: () => _key('KEY_RETURN')), RemoteButton(icon: Icons.home, onTap: () => _key('KEY_HOME')), RemoteButton(icon: Icons.play_arrow, onTap: () => _key('KEY_PLAY'))]),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: Column(children: [const Icon(Icons.add), _wideKey('VOL+', 'KEY_VOLUP'), const Icon(Icons.remove), _wideKey('VOL−', 'KEY_VOLDOWN')])), const SizedBox(width: 12), Expanded(child: Column(children: [const Icon(Icons.keyboard_arrow_up), _wideKey('CH ▲', 'KEY_CHUP'), const Icon(Icons.keyboard_arrow_down), _wideKey('CH ▼', 'KEY_CHDOWN')]))]),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [ _appKey('NETFLIX', 'KEY_NETFLIX'), _appKey('TV', 'KEY_TV'), _appKey('PRIME', 'KEY_APPS')]),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [_appKey('Disney+', 'KEY_APPS')]),
      ])))),
      const Padding(padding: EdgeInsets.fromLTRB(18, 0, 18, 12), child: Text('ملاحظة: يحتاج الهاتف والتلفاز إلى شبكة Wi‑Fi نفسها. التحكم بالأشعة تحت الحمراء غير متاح إلا على هاتف يحتوي IR Blaster.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 11))),
    ])),
  ));

  Widget _wideKey(String label, String key) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: SizedBox(width: 100, height: 26, child: OutlinedButton(onPressed: () => _key(key), style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, side: const BorderSide(color: Colors.white24)), child: Text(label, style: const TextStyle(fontSize: 10)))));
  Widget _appKey(String label, String key) => SizedBox(width: 68, height: 42, child: OutlinedButton(onPressed: () => _key(key), style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, side: const BorderSide(color: Colors.white24)), child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold))));
}

class RemoteButton extends StatelessWidget {
  const RemoteButton({super.key, required this.icon, required this.onTap, this.color = Colors.white, this.size = 46});
  final IconData icon; final VoidCallback onTap; final Color color; final double size;
  @override
  Widget build(BuildContext context) => Material(color: const Color(0xff090a0c), shape: const CircleBorder(), child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: SizedBox(width: size, height: size, child: Icon(icon, color: color, size: size * .48))));
}
