import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/kyc_entity.dart';
import '../controllers/document_upload_controller.dart';

final documentUploadProvider = NotifierProvider<
    DocumentUploadController,
    AsyncValue<DocumentUploadState>
>(
  DocumentUploadController.new,
);