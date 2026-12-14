import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../widgets/voice_widgets.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;
  @override State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final controller = PageController();
  int page = 0;
  final data = const [
    (Icons.record_voice_over_outlined, 'Текстээ дуу хоолой болго',
      'Монгол болон Англи бичвэрийг төхөөрөмжийн боломжит хоолойгоор сонсоорой.'),
    (Icons.auto_stories_outlined, 'Хаана ч, хэзээ ч суралц',
      'PDF, TXT болон зургаас таньсан текстээ хувийн сандаа хадгалаарай.'),
    (Icons.mic_none, 'Өөрийн дуу хоолой',
      'Өөрийн хоолойг зөвшөөрөлтэй бичиж, хадгалах болон сонсож шалгах боломжтой.'),
  ];
  @override void dispose() { controller.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(body: SafeArea(child: Padding(
    padding: const EdgeInsets.all(24), child: Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const VoiceLogo(size: 42),
        TextButton(onPressed: widget.onDone, child: const Text('Алгасах')),
      ]),
      Expanded(child: PageView.builder(controller: controller, itemCount: data.length,
        onPageChanged: (v) => setState(() => page = v), itemBuilder: (ctx, i) {
        final item = data[i];
        return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(width: 205, height: 205,
            decoration: BoxDecoration(shape: BoxShape.circle,
              gradient: LinearGradient(colors: [VFColors.primary.withValues(alpha: .28), VFColors.mint.withValues(alpha: .08)])),
            child: Icon(item.$1, size: 102, color: VFColors.lavender)),
          const SizedBox(height: 56),
          Text(item.$2, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center),
          const SizedBox(height: 18),
          Text(item.$3, style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center),
        ]);
      })),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(3, (i) =>
        Container(width: i == page ? 25 : 8, height: 8,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(color: i == page ? VFColors.primary : Colors.grey.withValues(alpha: .4),
            borderRadius: BorderRadius.circular(8))))),
      const SizedBox(height: 24),
      SizedBox(width: double.infinity, child: FilledButton(
        onPressed: page == 2 ? widget.onDone : () => controller.nextPage(
          duration: const Duration(milliseconds: 260), curve: Curves.easeOut),
        child: Text(page == 2 ? 'Эхлэх' : 'Үргэлжлүүлэх'))),
    ]))));
}
