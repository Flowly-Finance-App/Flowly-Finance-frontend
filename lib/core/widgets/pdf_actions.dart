import 'package:flutter/material.dart';
import '../constants/app_spacing.dart';
import '../utils/api_error.dart';
import '../utils/pdf_download_utils.dart';
import 'app_button.dart';
import 'error_success_widget.dart';

/// "Open PDF" and "Share PDF" buttons for a document the backend creates.
///
/// [download] must fetch the PDF from the backend, save it and return the file
/// path. It runs once; the saved file is then reused for the other button.
class PdfActions extends StatefulWidget {
  final Future<String> Function() download;

  /// Text sent along when sharing (e.g. "Flowly Finance - statement").
  final String shareText;
  final String? shareSubject;

  const PdfActions({
    super.key,
    required this.download,
    required this.shareText,
    this.shareSubject,
  });

  @override
  State<PdfActions> createState() => _PdfActionsState();
}

class _PdfActionsState extends State<PdfActions> {
  String? _path;
  String? _busy; // 'open' or 'share'
  String? _error;

  Future<String> _ensureFile() async => _path ??= await widget.download();

  Future<void> _run(String kind, Future<void> Function(String path) action) async {
    if (_busy != null) return;
    setState(() {
      _busy = kind;
      _error = null;
    });
    try {
      final path = await _ensureFile();
      await action(path);
    } catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[
          MessageBanner(type: MessageType.error, message: _error!),
          const SizedBox(height: AppSpacing.sm),
        ],
        AppButton(
          label: 'Download & Open PDF',
          isLoading: _busy == 'open',
          onPressed: _busy == null ? () => _run('open', openPdf) : null,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: 'Share PDF',
          isOutlined: true,
          isLoading: _busy == 'share',
          onPressed: _busy == null
              ? () => _run(
                    'share',
                    (path) => sharePdf(
                      path,
                      text: widget.shareText,
                      subject: widget.shareSubject,
                    ),
                  )
              : null,
        ),
      ],
    );
  }
}