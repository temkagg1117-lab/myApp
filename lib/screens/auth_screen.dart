import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../services/auth_service.dart';
import '../widgets/voice_widgets.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.auth});
  final AuthService auth;
  @override State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final form = GlobalKey<FormState>();
  bool register = false;
  bool hidden = true;

  @override void dispose() { name.dispose(); email.dispose(); password.dispose(); super.dispose(); }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    final success = register
        ? await widget.auth.register(name.text, email.text, password.text)
        : await widget.auth.signIn(email.text, password.text);
    if (!mounted) return;
    if (success) { Navigator.pop(context, true); }
    else { ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(widget.auth.error ?? 'Алдаа гарлаа.'))); }
  }

  Future<void> reset() async {
    if (!email.text.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Эхлээд имэйл хаягаа оруулна уу.')));
      return;
    }
    final ok = await widget.auth.sendPasswordReset(email.text);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok
        ? 'Нууц үг сэргээх заавар имэйл рүү илгээгдлээ.' : widget.auth.error ?? 'Алдаа гарлаа.')));
  }

  @override Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(), body: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Form(
        key: form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Center(child: VoiceLogo(size: 78)),
          const SizedBox(height: 20),
          Text(register ? 'Бүртгэл үүсгэх' : 'Тавтай морил',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(register ? 'Өөрийн материалыг cloud санд хадгалаарай.' : 'Сонсож суралцах аяллаа үргэлжлүүл.',
            textAlign: TextAlign.center),
          const SizedBox(height: 26),
          if (!widget.auth.configured) Card(child: Padding(
            padding: const EdgeInsets.all(16), child: Column(children: [
              const Icon(Icons.cloud_off, color: Colors.orange), const SizedBox(height: 8),
              const Text('Firebase тохируулаагүй байна.'),
              const Text('README-ийн flutterfire configure зааврыг дагана уу.', textAlign: TextAlign.center),
            ]))),
          if (register) ...[
            const SizedBox(height: 12),
            TextFormField(controller: name, textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Овог, нэр', prefixIcon: Icon(Icons.person_outline)),
              validator: (value) => (value ?? '').trim().length < 2 ? 'Нэрээ оруулна уу.' : null),
            const SizedBox(height: 12),
          ],
          TextFormField(controller: email, keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Имэйл', prefixIcon: Icon(Icons.mail_outline)),
            validator: (value) => (value ?? '').contains('@') ? null : 'Зөв имэйл хаяг оруулна уу.'),
          const SizedBox(height: 14),
          TextFormField(controller: password, obscureText: hidden,
            autofillHints: [register ? AutofillHints.newPassword : AutofillHints.password],
            decoration: InputDecoration(labelText: 'Нууц үг', prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(onPressed: () => setState(() => hidden = !hidden),
                icon: Icon(hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined))),
            validator: (value) => (value ?? '').length < 6 ? '6-аас дээш тэмдэгт шаардлагатай.' : null),
          if (!register) Align(alignment: Alignment.centerRight, child: TextButton(
            onPressed: widget.auth.configured ? reset : null, child: const Text('Нууц үг мартсан?'))),
          const SizedBox(height: 14),
          ListenableBuilder(listenable: widget.auth, builder: (ctx, _) => FilledButton(
            onPressed: widget.auth.busy || !widget.auth.configured ? null : submit,
            child: widget.auth.busy ? const SizedBox(width: 21, height: 21,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(register ? 'Бүртгүүлэх' : 'Нэвтрэх'))),
          const SizedBox(height: 8),
          TextButton(onPressed: () => setState(() => register = !register),
            child: Text(register ? 'Бүртгэлтэй юу? Нэвтрэх' : 'Бүртгэл байхгүй юу? Бүртгүүлэх')),
          const SizedBox(height: 14),
          const Center(child: Text('Төхөөрөмжийн local санг зочин горимоор ашиглаж болно.',
            textAlign: TextAlign.center, style: TextStyle(color: VFColors.lavender))),
        ]))))));
  }
}
