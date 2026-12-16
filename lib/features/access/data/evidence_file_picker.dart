import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speedygo_merchant_app/app/theme/app_theme.dart';
import 'package:speedygo_merchant_app/core/constants/app_strings.dart';

/// Result of an evidence file selection (UI or test fixture).
class EvidencePickedFile {
  const EvidencePickedFile({required this.filename, required this.bytes});

  final String filename;
  final Uint8List bytes;
}

/// How the merchant captures a registration document.
enum EvidenceCaptureSource {
  camera,
  gallery,
  files,
}

/// Abstraction over camera / gallery / Files so tests can inject fixtures.
abstract class EvidenceFilePicker {
  /// Legacy entry used by fixtures — prefers files when no chooser is shown.
  Future<EvidencePickedFile?> pickEvidence();

  Future<EvidencePickedFile?> pickEvidenceFrom(EvidenceCaptureSource source);
}

/// Professional chooser: take a photo, pick from gallery, or choose a PDF/image file.
Future<EvidenceCaptureSource?> showEvidenceCaptureSheet(
  BuildContext context,
) {
  return showModalBottomSheet<EvidenceCaptureSource>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  AppStrings.regCaptureTitle,
                  key: const Key('merchant-evidence-capture-title'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  AppStrings.regCaptureSubtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              ListTile(
                key: const Key('merchant-evidence-capture-camera'),
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text(AppStrings.regCaptureCamera),
                subtitle: const Text(AppStrings.regCaptureCameraHint),
                onTap: () => Navigator.pop(ctx, EvidenceCaptureSource.camera),
              ),
              ListTile(
                key: const Key('merchant-evidence-capture-gallery'),
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text(AppStrings.regCaptureGallery),
                subtitle: const Text(AppStrings.regCaptureGalleryHint),
                onTap: () => Navigator.pop(ctx, EvidenceCaptureSource.gallery),
              ),
              ListTile(
                key: const Key('merchant-evidence-capture-files'),
                leading: const Icon(Icons.upload_file_outlined),
                title: const Text(AppStrings.regCaptureFiles),
                subtitle: const Text(AppStrings.regCaptureFilesHint),
                onTap: () => Navigator.pop(ctx, EvidenceCaptureSource.files),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class PlatformEvidenceFilePicker implements EvidenceFilePicker {
  PlatformEvidenceFilePicker({ImagePicker? imagePicker})
      : _images = imagePicker ?? ImagePicker();

  final ImagePicker _images;

  static const _allowedExtensions = ['pdf', 'png', 'jpg', 'jpeg'];

  @override
  Future<EvidencePickedFile?> pickEvidence() =>
      pickEvidenceFrom(EvidenceCaptureSource.files);

  @override
  Future<EvidencePickedFile?> pickEvidenceFrom(
    EvidenceCaptureSource source,
  ) async {
    switch (source) {
      case EvidenceCaptureSource.camera:
        return _pickImage(ImageSource.camera);
      case EvidenceCaptureSource.gallery:
        return _pickImage(ImageSource.gallery);
      case EvidenceCaptureSource.files:
        return _pickFiles();
    }
  }

  Future<EvidencePickedFile?> _pickImage(ImageSource source) async {
    try {
      final shot = await _images.pickImage(
        source: source,
        imageQuality: 92,
        maxWidth: 2400,
        requestFullMetadata: false,
      );
      if (shot == null) return null;
      final bytes = await shot.readAsBytes();
      if (bytes.isEmpty) return null;
      final name = shot.name.isNotEmpty
          ? shot.name
          : 'document_${DateTime.now().millisecondsSinceEpoch}.jpg';
      return EvidencePickedFile(filename: name, bytes: bytes);
    } on MissingPluginException catch (e) {
      developer.log('image_picker missing: $e', name: 'EvidenceFilePicker');
      rethrow;
    }
  }

  Future<EvidencePickedFile?> _pickFiles() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: _allowedExtensions,
      );
      if (files.isEmpty) return null;
      final file = files.first;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      final filename = file.name.isNotEmpty
          ? file.name
          : 'document_${DateTime.now().millisecondsSinceEpoch}.bin';
      return EvidencePickedFile(filename: filename, bytes: bytes);
    } on MissingPluginException catch (e) {
      developer.log('file_picker missing: $e', name: 'EvidenceFilePicker');
      rethrow;
    }
  }
}

/// When `--dart-define=ACCEPTANCE_EVIDENCE_PICKER=true`, returns a harmless PNG
/// labeled for SpeedyGo registration lifecycle acceptance.
class AcceptanceFixtureEvidenceFilePicker implements EvidenceFilePicker {
  const AcceptanceFixtureEvidenceFilePicker();

  static const acceptancePickerEnabled = bool.fromEnvironment(
    'ACCEPTANCE_EVIDENCE_PICKER',
    defaultValue: false,
  );

  /// Minimal valid 1×1 PNG (not a real business document).
  static final Uint8List fixturePngBytes = Uint8List.fromList(<int>[
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
    0x00,
    0x00,
    0x00,
    0x0D,
    0x49,
    0x48,
    0x44,
    0x52,
    0x00,
    0x00,
    0x00,
    0x01,
    0x00,
    0x00,
    0x00,
    0x01,
    0x08,
    0x02,
    0x00,
    0x00,
    0x00,
    0x90,
    0x77,
    0x53,
    0xDE,
    0x00,
    0x00,
    0x00,
    0x0C,
    0x49,
    0x44,
    0x41,
    0x54,
    0x08,
    0xD7,
    0x63,
    0xF8,
    0xCF,
    0xC0,
    0x00,
    0x00,
    0x00,
    0x03,
    0x00,
    0x01,
    0x00,
    0x05,
    0xFE,
    0xD4,
    0xEF,
    0x00,
    0x00,
    0x00,
    0x00,
    0x49,
    0x45,
    0x4E,
    0x44,
    0xAE,
    0x42,
    0x60,
    0x82,
  ]);

  @override
  Future<EvidencePickedFile?> pickEvidence() async {
    return EvidencePickedFile(
      filename: 'TEST_FIXTURE_NOT_A_REAL_BUSINESS_DOCUMENT.png',
      bytes: fixturePngBytes,
    );
  }

  @override
  Future<EvidencePickedFile?> pickEvidenceFrom(
    EvidenceCaptureSource source,
  ) =>
      pickEvidence();
}

final evidenceFilePickerProvider = Provider<EvidenceFilePicker>((ref) {
  if (AcceptanceFixtureEvidenceFilePicker.acceptancePickerEnabled) {
    return const AcceptanceFixtureEvidenceFilePicker();
  }
  return PlatformEvidenceFilePicker();
});
