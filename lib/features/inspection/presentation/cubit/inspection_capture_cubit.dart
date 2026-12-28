import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../listings/domain/entities/damage_hotspot.dart';
import '../../domain/entities/inspection_capture.dart';
import '../../domain/entities/inspection_request.dart';
import '../../domain/services/photo_services.dart';
import '../../domain/usecases/inspection_usecases.dart';
import '../../domain/usecases/publish_inspection.dart';

/// The steps of an inspection, in order.
enum CaptureStep {
  exterior('Exterior'),
  interior('Interior'),
  photos('Photos'),
  damage('Damage'),
  review('Review');

  const CaptureStep(this.label);

  final String label;
}

enum CaptureStatus { loading, ready, publishing, published, loadFailure }

class InspectionCaptureState extends Equatable {
  const InspectionCaptureState({
    required this.capture,
    this.status = CaptureStatus.loading,
    this.step = CaptureStep.exterior,
    this.request,
    this.uploadedCount = 0,
    this.uploadTotal = 0,
    this.message,
  });

  final CaptureStatus status;
  final CaptureStep step;
  final InspectionRequest? request;
  final InspectionCapture capture;

  /// Upload progress while [status] is publishing.
  final int uploadedCount;
  final int uploadTotal;

  /// An error to show (load failure, failed upload).
  final String? message;

  double get uploadProgress =>
      uploadTotal == 0 ? 0 : uploadedCount / uploadTotal;

  InspectionCaptureState copyWith({
    CaptureStatus? status,
    CaptureStep? step,
    InspectionRequest? request,
    InspectionCapture? capture,
    int? uploadedCount,
    int? uploadTotal,
    String? Function()? message,
  }) {
    return InspectionCaptureState(
      status: status ?? this.status,
      step: step ?? this.step,
      request: request ?? this.request,
      capture: capture ?? this.capture,
      uploadedCount: uploadedCount ?? this.uploadedCount,
      uploadTotal: uploadTotal ?? this.uploadTotal,
      message: message != null ? message() : this.message,
    );
  }

  @override
  List<Object?> get props => [
    status,
    step,
    request,
    capture,
    uploadedCount,
    uploadTotal,
    message,
  ];
}

/// The whole inspection: guided photos, damage notes, upload, publish.
///
/// Every change is saved to the draft on the phone straight away, so the
/// inspector can close the app and carry on later without losing photos.
class InspectionCaptureCubit extends Cubit<InspectionCaptureState> {
  InspectionCaptureCubit({
    required this._getRequest,
    required this._drafts,
    required this._publish,
  }) : super(
         const InspectionCaptureState(
           capture: InspectionCapture(requestId: ''),
         ),
       );

  final GetInspectionRequest _getRequest;
  final CaptureDraftStore _drafts;
  final PublishInspection _publish;

  /// Saves run one after another. Two overlapping saves of the same file
  /// (photos taken quickly) could otherwise finish in the wrong order and
  /// leave the older version on disk.
  Future<void> _saving = Future.value();
  int _ids = 0;

  InspectionCapture get _capture => state.capture;

  Future<void> load(String requestId) async {
    emit(
      InspectionCaptureState(capture: InspectionCapture(requestId: requestId)),
    );
    final result = await _getRequest(requestId);
    await result.fold(
      (failure) async => emit(
        state.copyWith(
          status: CaptureStatus.loadFailure,
          message: () => failure.message,
        ),
      ),
      (request) async {
        final draft =
            await _drafts.load(requestId) ??
            InspectionCapture(requestId: requestId);
        emit(
          state.copyWith(
            status: CaptureStatus.ready,
            request: request,
            capture: draft,
            step: _resumeStep(draft),
          ),
        );
      },
    );
  }

  /// Picks up where the inspector stopped.
  static CaptureStep _resumeStep(InspectionCapture c) {
    if (!c.exteriorComplete) return CaptureStep.exterior;
    if (c.interior.isNotEmpty && !c.interiorComplete) {
      return CaptureStep.interior;
    }
    if (c.interior.isEmpty && c.shots.isEmpty) return CaptureStep.interior;
    return CaptureStep.review;
  }

  void goTo(CaptureStep step) {
    if (state.status != CaptureStatus.ready) return;
    emit(state.copyWith(step: step, message: () => null));
  }

  void next() {
    final i = state.step.index;
    if (i < CaptureStep.values.length - 1) goTo(CaptureStep.values[i + 1]);
  }

  void back() {
    final i = state.step.index;
    if (i > 0) goTo(CaptureStep.values[i - 1]);
  }

  // Spins

  Future<void> exteriorPhotoTaken(String tempPath) async {
    if (_capture.exteriorComplete) return;
    final path = await _drafts.keepPhoto(_capture.requestId, 'ext', tempPath);
    // Checked again: another photo may have completed the spin meanwhile.
    if (_capture.exteriorComplete) return _drafts.deletePhoto(path);
    await _update(_capture.copyWith(exterior: [..._capture.exterior, path]));
  }

  Future<void> undoExterior() => _undo(SpinView.exterior);

  Future<void> interiorPhotoTaken(String tempPath) async {
    if (_capture.interiorComplete) return;
    final path = await _drafts.keepPhoto(_capture.requestId, 'int', tempPath);
    if (_capture.interiorComplete) return _drafts.deletePhoto(path);
    await _update(_capture.copyWith(interior: [..._capture.interior, path]));
  }

  Future<void> undoInterior() => _undo(SpinView.interior);

  /// Deletes the last photo of a spin, and any damage marked on it.
  Future<void> _undo(SpinView view) async {
    final spin = view == SpinView.exterior
        ? _capture.exterior
        : _capture.interior;
    if (spin.isEmpty) return;
    final removed = spin.last;
    final frame = spin.length - 1;
    final kept = spin.sublist(0, frame);
    final damage = [
      for (final d in _capture.damage)
        if (!(d.view == view && d.frame == frame)) d,
    ];
    await _update(
      view == SpinView.exterior
          ? _capture.copyWith(exterior: kept, damage: damage)
          : _capture.copyWith(interior: kept, damage: damage),
    );
    await _drafts.deletePhoto(removed);
  }

  /// Throws away the interior spin, to skip it or start it again.
  Future<void> clearInterior() async {
    final removed = _capture.interior;
    await _update(
      _capture.copyWith(
        interior: const [],
        damage: [
          for (final d in _capture.damage)
            if (d.view != SpinView.interior) d,
        ],
      ),
    );
    for (final path in removed) {
      await _drafts.deletePhoto(path);
    }
  }

  // Labelled interior shots

  Future<void> shotTaken(InteriorShot shot, String tempPath) async {
    final old = _capture.shots[shot];
    final path = await _drafts.keepPhoto(
      _capture.requestId,
      'shot_${shot.name}',
      tempPath,
    );
    await _update(_capture.copyWith(shots: {..._capture.shots, shot: path}));
    if (old != null) await _drafts.deletePhoto(old);
  }

  Future<void> removeShot(InteriorShot shot) async {
    final old = _capture.shots[shot];
    if (old == null) return;
    await _update(_capture.copyWith(shots: {..._capture.shots}..remove(shot)));
    await _drafts.deletePhoto(old);
  }

  // Damage

  Future<void> addDamage({
    required SpinView view,
    required int frame,
    required double x,
    required double y,
    required String title,
    required String note,
    required DamageSeverity severity,
    String? closeUpTempPath,
  }) async {
    final id = '${DateTime.now().millisecondsSinceEpoch}${_ids++}';
    final closeUp = closeUpTempPath == null
        ? null
        : await _drafts.keepPhoto(
            _capture.requestId,
            'damage',
            closeUpTempPath,
          );
    final note0 = DamageNote(
      id: id,
      view: view,
      frame: frame,
      x: x.clamp(0, 1),
      y: y.clamp(0, 1),
      title: title.trim(),
      note: note.trim(),
      severity: severity,
      closeUpPath: closeUp,
    );
    await _update(_capture.copyWith(damage: [..._capture.damage, note0]));
  }

  Future<void> removeDamage(String id) async {
    final note = _capture.damage.where((d) => d.id == id).firstOrNull;
    if (note == null) return;
    await _update(
      _capture.copyWith(
        damage: [
          for (final d in _capture.damage)
            if (d.id != id) d,
        ],
      ),
    );
    if (note.closeUpPath != null) await _drafts.deletePhoto(note.closeUpPath!);
  }

  // Publishing

  Future<void> publish() async {
    final request = state.request;
    if (request == null || state.status != CaptureStatus.ready) return;
    emit(
      state.copyWith(
        status: CaptureStatus.publishing,
        uploadedCount: 0,
        uploadTotal: _capture.photos.length,
        message: () => null,
      ),
    );
    final result = await _publish(
      request: request,
      capture: _capture,
      onProgress: (done, total) {
        if (!isClosed) {
          emit(state.copyWith(uploadedCount: done, uploadTotal: total));
        }
      },
      // Remember each upload, so a retry doesn't send it again.
      onUploaded: (key, url) {
        if (!isClosed) {
          emit(
            state.copyWith(
              capture: _capture.copyWith(
                uploaded: {..._capture.uploaded, key: url},
              ),
            ),
          );
        }
      },
    );
    if (isClosed) return;
    await result.fold(
      (failure) async {
        emit(
          state.copyWith(
            status: CaptureStatus.ready,
            step: CaptureStep.review,
            message: () => failure.message,
          ),
        );
        await _persist();
      },
      (listing) async {
        emit(state.copyWith(status: CaptureStatus.published));
        await _saving;
        await _drafts.clear(_capture.requestId);
      },
    );
  }

  /// Deletes every photo of this inspection from the phone.
  Future<void> discard() async {
    await _saving;
    await _drafts.clear(_capture.requestId);
    emit(
      state.copyWith(capture: InspectionCapture(requestId: _capture.requestId)),
    );
  }

  Future<void> _update(InspectionCapture capture) async {
    emit(state.copyWith(capture: capture, message: () => null));
    await _persist();
  }

  Future<void> _persist() {
    final snapshot = _capture;
    // The draft is a safety net: if saving fails (disk full) the inspection
    // carries on with the photos in memory rather than crashing.
    return _saving = _saving
        .then((_) => _drafts.save(snapshot))
        .catchError((Object _) {});
  }
}
