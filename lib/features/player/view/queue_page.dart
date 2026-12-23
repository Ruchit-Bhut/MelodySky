import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/glow_page.dart';

import '../widgets/up_next_list.dart';

/// The whole queue.
class QueuePage extends StatelessWidget {
  const QueuePage({super.key});

  @override
  Widget build(BuildContext context) {
    return GlowPage(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Queue')),
        // Picking a song goes back to the player, which shows it.
        body: CustomScrollView(
          slivers: [UpNextList(onPlayed: () => Navigator.pop(context, true))],
        ),
      ),
    );
  }
}
