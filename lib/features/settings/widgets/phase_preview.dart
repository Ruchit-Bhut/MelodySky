import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_gradients.dart';
import '../../../core/theme/time_phase.dart';

/// The four phases as small swatches of their two lights.
class PhasePreview extends StatelessWidget {
  const PhasePreview({super.key});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        children: [
          for (final phase in TimePhase.values)
            Expanded(
              child: Column(
                children: [
                  Container(
                    height: 36,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      gradient: LinearGradient(
                        colors: [
                          AppGradients.tones(phase, brightness).$1,
                          AppGradients.tones(phase, brightness).$2,
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    phase.label,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
