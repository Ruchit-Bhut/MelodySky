import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../cast/cubit/cast_cubit.dart';
import '../../cast/widgets/cast_sheet.dart';

class PlayerTopBar extends StatelessWidget {
  const PlayerTopBar({super.key, required this.onClose, required this.onMore});

  final VoidCallback onClose;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Close player',
            icon: const Icon(PhosphorIconsRegular.caretDown),
            onPressed: onClose,
          ),
          Expanded(
            child: BlocSelector<CastCubit, CastState, String?>(
              selector: (s) => s.casting ? s.device?.name : null,
              builder: (context, device) => Center(
                child: device != null
                    ? Text(
                        'Playing on $device',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge,
                      )
                    : Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.outline,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
              ),
            ),
          ),
          const CastButton(),
          IconButton(
            tooltip: 'More options',
            icon: const Icon(PhosphorIconsRegular.dotsThreeVertical),
            onPressed: onMore,
          ),
        ],
      ),
    );
  }
}
