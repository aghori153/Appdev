import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../listings/domain/entities/damage_hotspot.dart';
import '../../../listings/presentation/spin/severity_colors.dart';
import '../../domain/entities/inspection_capture.dart';
import '../cubit/inspection_capture_cubit.dart';
import '../pages/single_shot_camera_page.dart';

/// Marks damage on the spin photos: pick a photo, tap where the damage is,
/// describe it. Uses the same 16:10 frame as the buyer's 360° viewer, so a
/// dot lands in the same place for the buyer as for the inspector.
class DamageMarkingStep extends StatefulWidget {
  const DamageMarkingStep({super.key, required this.capture});

  final InspectionCapture capture;

  static const frameAspectRatio = 16 / 10;

  @override
  State<DamageMarkingStep> createState() => _DamageMarkingStepState();
}

class _DamageMarkingStepState extends State<DamageMarkingStep> {
  SpinView _view = SpinView.exterior;
  int _frame = 0;

  List<String> get _frames => _view == SpinView.exterior
      ? widget.capture.exterior
      : widget.capture.interior;

  Future<void> _mark(Offset fraction) async {
    final cubit = context.read<InspectionCaptureCubit>();
    final result = await showModalBottomSheet<DamageFormResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DamageFormSheet(view: _view),
    );
    if (result == null) return;
    await cubit.addDamage(
      view: _view,
      frame: _frame,
      x: fraction.dx,
      y: fraction.dy,
      title: result.title,
      note: result.note,
      severity: result.severity,
      closeUpTempPath: result.closeUpTempPath,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final frames = _frames;
    final frame = frames.isEmpty ? 0 : _frame.clamp(0, frames.length - 1);
    final onFrame = [
      for (final d in widget.capture.damage)
        if (d.view == _view && d.frame == frame) d,
    ];

    return ListView(
      padding: AppSpacing.screen,
      children: [
        if (widget.capture.interior.isNotEmpty) ...[
          SegmentedButton<SpinView>(
            segments: const [
              ButtonSegment(value: SpinView.exterior, label: Text('Exterior')),
              ButtonSegment(value: SpinView.interior, label: Text('Interior')),
            ],
            selected: {_view},
            onSelectionChanged: (s) => setState(() {
              _view = s.first;
              _frame = 0;
            }),
          ),
          AppSpacing.gapMd,
        ],
        Text(
          'Turn to the photo where the damage shows best, then tap on it.',
          style: theme.textTheme.bodyMedium,
        ),
        AppSpacing.gapMd,
        if (frames.isEmpty)
          const Text('Take the spin photos first.')
        else ...[
          ClipRRect(
            borderRadius: AppRadius.card,
            child: AspectRatio(
              aspectRatio: DamageMarkingStep.frameAspectRatio,
              child: LayoutBuilder(
                builder: (context, box) => GestureDetector(
                  key: const Key('damage-frame'),
                  onTapUp: (details) => _mark(
                    Offset(
                      details.localPosition.dx / box.maxWidth,
                      details.localPosition.dy / box.maxHeight,
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(
                        File(frames[frame]),
                        fit: BoxFit.cover,
                        cacheWidth: 1280,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) =>
                            const ColoredBox(color: Colors.black12),
                      ),
                      for (final d in onFrame)
                        Positioned(
                          left: d.x * box.maxWidth - 12,
                          top: d.y * box.maxHeight - 12,
                          child: _Dot(
                            color: severityColor(context, d.severity),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Slider(
            key: const Key('damage-frame-slider'),
            value: frame.toDouble(),
            max: (frames.length - 1).toDouble().clamp(0, double.infinity),
            divisions: frames.length > 1 ? frames.length - 1 : null,
            label: 'Photo ${frame + 1}',
            onChanged: frames.length > 1
                ? (v) => setState(() => _frame = v.round())
                : null,
          ),
        ],
        AppSpacing.gapSm,
        Text(
          widget.capture.damage.isEmpty
              ? 'No damage marked. If the car is clean, carry on.'
              : 'Marked damage (${widget.capture.damage.length})',
          style: theme.textTheme.titleSmall,
        ),
        for (final d in widget.capture.damage)
          ListTile(
            key: Key('damage-${d.id}'),
            contentPadding: EdgeInsets.zero,
            leading: _Dot(color: severityColor(context, d.severity)),
            title: Text(d.title),
            subtitle: Text(
              '${d.severity.label} · ${d.view.name} photo ${d.frame + 1}'
              '${d.closeUpPath != null ? ' · close-up' : ''}',
            ),
            trailing: IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.delete_outline),
              onPressed: () =>
                  context.read<InspectionCaptureCubit>().removeDamage(d.id),
            ),
            onTap: () => setState(() {
              _view = d.view;
              _frame = d.frame;
            }),
          ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
      ),
    );
  }
}

/// What the inspector entered for one damage point.
class DamageFormResult {
  const DamageFormResult({
    required this.title,
    required this.note,
    required this.severity,
    this.closeUpTempPath,
  });

  final String title;
  final String note;
  final DamageSeverity severity;
  final String? closeUpTempPath;
}

/// Bottom sheet describing one damage point.
class DamageFormSheet extends StatefulWidget {
  const DamageFormSheet({super.key, required this.view});

  final SpinView view;

  @override
  State<DamageFormSheet> createState() => _DamageFormSheetState();
}

class _DamageFormSheetState extends State<DamageFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _note = TextEditingController();
  DamageSeverity _severity = DamageSeverity.minor;
  String? _closeUp;

  List<String> get _quickTitles => widget.view == SpinView.exterior
      ? const ['Scratch', 'Dent', 'Paint chip', 'Crack', 'Rust']
      : const ['Stain', 'Tear', 'Wear', 'Crack', 'Missing part'];

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _takeCloseUp() async {
    final path = await SingleShotCameraPage.open(
      context,
      title: 'Damage close-up',
      hint: 'Fill the frame with the damage',
    );
    if (path != null && mounted) setState(() => _closeUp = path);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      DamageFormResult(
        title: _title.text,
        note: _note.text,
        severity: _severity,
        closeUpTempPath: _closeUp,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Keeps the form above the keyboard.
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Describe the damage',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            AppSpacing.gapMd,
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final t in _quickTitles)
                  ActionChip(
                    label: Text(t),
                    onPressed: () => setState(() => _title.text = t),
                  ),
              ],
            ),
            AppSpacing.gapMd,
            TextFormField(
              key: const Key('damage-title'),
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'What is it?'),
              validator: (v) =>
                  (v?.trim() ?? '').isEmpty ? 'Name the damage' : null,
            ),
            AppSpacing.gapMd,
            TextFormField(
              key: const Key('damage-note'),
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Note for buyers (optional)',
                hintText: 'Size, whether it needs repair...',
              ),
            ),
            AppSpacing.gapMd,
            SegmentedButton<DamageSeverity>(
              segments: [
                for (final s in DamageSeverity.values)
                  ButtonSegment(value: s, label: Text(s.label)),
              ],
              selected: {_severity},
              onSelectionChanged: (s) => setState(() => _severity = s.first),
            ),
            AppSpacing.gapMd,
            OutlinedButton.icon(
              key: const Key('damage-closeup'),
              onPressed: _takeCloseUp,
              icon: Icon(
                _closeUp == null ? Icons.add_a_photo_outlined : Icons.check,
              ),
              label: Text(
                _closeUp == null ? 'Add a close-up photo' : 'Close-up added',
              ),
            ),
            AppSpacing.gapLg,
            FilledButton(
              key: const Key('damage-save'),
              onPressed: _save,
              child: const Text('Save damage'),
            ),
          ],
        ),
      ),
    );
  }
}
