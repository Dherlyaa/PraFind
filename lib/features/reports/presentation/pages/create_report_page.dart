import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/utils/app_logger.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/prafind_brand.dart';
import '../../../../core/utils/snackbar_helper.dart';
import '../../../auth/data/auth_session_service.dart';
import '../../../auth/domain/auth_session.dart';
import '../../domain/report_model.dart';
import '../../domain/report_validator.dart';
import '../providers/create_report_provider.dart';

class CreateReportPage extends ConsumerStatefulWidget {
  const CreateReportPage({super.key});

  @override
  ConsumerState<CreateReportPage> createState() => _CreateReportPageState();
}

class _CreateReportPageState extends ConsumerState<CreateReportPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  static const String _legacyGpsPlaceholder =
      'Perkiraan lokasi GPS (tambahkan gedung)';

  final _locationController = TextEditingController();
  final _locationFocusNode = FocusNode();
  bool _showGpsLocationAlert = false;
  DateTime? _gpsDetectedAt;
  double? _gpsAccuracyMeters;
  final _descriptionController = TextEditingController();
  final _reporterNameController = TextEditingController(
    text: AuthSession.currentUserName,
  );
  static const String _otherCategoryOption = 'Lainnya';
  static const List<String> _presetCategories = [
    'Elektronik',
    'Dokumen',
    'Kunci',
    'Pakaian',
    _otherCategoryOption,
  ];

  static const List<String> _quickLocations = [
    'Perpustakaan',
    'Kantin',
    'Gedung B Lt. 2',
    'Parkiran Basement',
    'Lobby Utama',
  ];

  final _customCategoryController = TextEditingController();
  final _contactController = TextEditingController();
  final _secondaryContactController = TextEditingController();
  final _picker = ImagePicker();

  String _selectedType = 'LOST';
  String _selectedCategory = 'Elektronik';
  String _campusEmail = '';
  DateTime _eventDate = DateTime.now();
  XFile? _imageFile;
  bool _isLocationLoading = false;
  bool _isPickingImage = false;
  bool _isSubmittingReport = false;
  bool _isRestoringDraft = true;
  bool _draftExists = false;
  Timer? _draftSaveTimer;

  String get _draftKey =>
      'prafind_report_draft_v1_${AuthSession.currentUserId}';

  @override
  void initState() {
    super.initState();
    _titleController.addListener(_scheduleDraftSave);
    _locationController.addListener(_scheduleDraftSave);
    _customCategoryController.addListener(_scheduleDraftSave);
    _descriptionController.addListener(_scheduleDraftSave);
    _reporterNameController.addListener(_scheduleDraftSave);
    _contactController.addListener(_scheduleDraftSave);
    _secondaryContactController.addListener(_scheduleDraftSave);
    _restoreDraft();
  }

  Future<void> _restoreDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawDraft = prefs.getString(_draftKey);
      if (rawDraft != null) {
        final draft = jsonDecode(rawDraft) as Map<String, dynamic>;
        if (!mounted) return;
        final rawCategory = draft['category']?.toString() ?? 'Elektronik';
        final rawCustomCategory = draft['customCategory']?.toString() ?? '';
        final isPreset = _presetCategories.contains(rawCategory);
        setState(() {
          _titleController.text = draft['title']?.toString() ?? '';
          _locationController.text = draft['location']?.toString() ?? '';
          _descriptionController.text = draft['description']?.toString() ?? '';
          _reporterNameController.text =
              draft['reporterName']?.toString() ?? AuthSession.currentUserName;
          _contactController.text = draft['contact']?.toString() ?? '';
          _secondaryContactController.text =
              draft['secondaryContact']?.toString() ?? '';
          _selectedType = draft['type'] == 'FOUND' ? 'FOUND' : 'LOST';
          if (isPreset) {
            _selectedCategory = rawCategory;
            _customCategoryController.text = rawCategory == _otherCategoryOption
                ? rawCustomCategory
                : '';
          } else {
            _selectedCategory = _otherCategoryOption;
            _customCategoryController.text = rawCategory.trim().isNotEmpty
                ? rawCategory
                : rawCustomCategory;
          }
          _eventDate =
              DateTime.tryParse(draft['eventDate']?.toString() ?? '') ??
              DateTime.now();
          _draftExists = true;
        });
      }
    } catch (_) {
      // Draf rusak/versi lama tidak menghalangi pengguna membuat laporan baru.
    }

    try {
      final email = (await AuthSessionService().getActiveEmail())?.trim() ?? '';
      if (!mounted) return;
      if (email.isNotEmpty) {
        setState(() {
          _campusEmail = email;
          if (_contactController.text.isEmpty) {
            _contactController.text = email;
          }
        });
      }
    } catch (_) {
      // Jika sesi email belum tersedia, kolom kontak tetap bisa diisi manual.
    } finally {
      _isRestoringDraft = false;
    }
  }

  void _scheduleDraftSave() {
    if (_isRestoringDraft) return;
    _draftSaveTimer?.cancel();
    _draftSaveTimer = Timer(const Duration(milliseconds: 450), _saveDraft);
  }

  Future<void> _saveDraft() async {
    if (_isRestoringDraft) return;
    final prefs = await SharedPreferences.getInstance();
    final currentContact = _contactController.text.trim();
    final hasCustomContact =
        currentContact.isNotEmpty && currentContact != _campusEmail;
    final hasContent =
        _titleController.text.trim().isNotEmpty ||
        _locationController.text.trim().isNotEmpty ||
        _descriptionController.text.trim().isNotEmpty ||
        hasCustomContact ||
        _secondaryContactController.text.trim().isNotEmpty ||
        _customCategoryController.text.trim().isNotEmpty ||
        _reporterNameController.text.trim() != AuthSession.currentUserName ||
        _selectedType != 'LOST' ||
        _selectedCategory != 'Elektronik' ||
        _eventDate.difference(DateTime.now()).inMinutes.abs() > 1;
    if (!hasContent) {
      await prefs.remove(_draftKey);
      if (mounted && _draftExists) setState(() => _draftExists = false);
      return;
    }
    await prefs.setString(
      _draftKey,
      jsonEncode({
        'title': _titleController.text,
        'location': _locationController.text,
        'description': _descriptionController.text,
        'reporterName': _reporterNameController.text,
        'contact': _contactController.text,
        'secondaryContact': _secondaryContactController.text,
        'type': _selectedType,
        'category': _selectedCategory,
        'customCategory': _customCategoryController.text,
        'eventDate': _eventDate.toIso8601String(),
      }),
    );
    if (mounted && !_draftExists) setState(() => _draftExists = true);
  }

  Future<void> _clearDraft() async {
    _draftSaveTimer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_draftKey);
    if (!mounted) return;
    setState(() {
      _draftExists = false;
      _titleController.clear();
      _locationController.clear();
      _descriptionController.clear();
      _reporterNameController.text = AuthSession.currentUserName;
      _contactController.text = _campusEmail;
      _secondaryContactController.clear();
      _customCategoryController.clear();
      _selectedType = 'LOST';
      _selectedCategory = 'Elektronik';
      _eventDate = DateTime.now();
      _imageFile = null;
      _showGpsLocationAlert = false;
      _gpsDetectedAt = null;
      _gpsAccuracyMeters = null;
    });
  }

  @override
  void dispose() {
    _draftSaveTimer?.cancel();
    _titleController.dispose();
    _locationController.dispose();
    _locationFocusNode.dispose();
    _descriptionController.dispose();
    _reporterNameController.dispose();
    _customCategoryController.dispose();
    _contactController.dispose();
    _secondaryContactController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_isPickingImage) return;
    setState(() => _isPickingImage = true);
    AppLogger.info('CreateReport', 'Membuka pemilih gambar (${source.name})');
    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 55,
        maxWidth: 640,
        maxHeight: 640,
      );
      if (!mounted) return;
      if (pickedFile != null) {
        AppLogger.info(
          'CreateReport',
          'Gambar berhasil dipilih: ${pickedFile.name}',
        );
        setState(() => _imageFile = pickedFile);
      } else {
        AppLogger.info(
          'CreateReport',
          'Pengambilan gambar dibatalkan pengguna',
        );
      }
    } catch (e, stackTrace) {
      AppLogger.error(
        'CreateReport',
        'Gagal mengambil gambar',
        error: e,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      showAppSnackBar(context, 'Gagal mengambil gambar: $e');
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  String _formatGpsTime(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  String _gpsStatusMeta() {
    final time = _gpsDetectedAt;
    if (time == null) return '';
    final clock = _formatGpsTime(time);
    final accuracy = _gpsAccuracyMeters;
    if (accuracy != null) {
      return 'akurasi ±${accuracy.round()} m • $clock';
    }
    return clock;
  }

  Future<void> _getCurrentLocation() async {
    AppLogger.info('CreateReport', 'Memulai pengambilan lokasi GPS');
    setState(() => _isLocationLoading = true);
    try {
      final position = await _fetchDevicePosition();
      if (!mounted) return;
      // Catat kejadian lokasi tanpa mengekspos koordinat presisi ke log (P12)
      AppLogger.info(
        'CreateReport',
        'Lokasi GPS berhasil didapatkan (koordinat disamarkan)',
      );
      final currentText = _locationController.text.trim();
      final hadLegacyPlaceholder = currentText == _legacyGpsPlaceholder;
      final needsDetail = currentText.isEmpty || hadLegacyPlaceholder;
      final accuracy = position.accuracy;
      setState(() {
        if (hadLegacyPlaceholder) {
          _locationController.clear();
        }
        _gpsDetectedAt = DateTime.now();
        _gpsAccuracyMeters = (accuracy.isFinite && accuracy > 0)
            ? accuracy
            : null;
        _showGpsLocationAlert = needsDetail;
        _isLocationLoading = false;
      });
      if (needsDetail) {
        _locationFocusNode.requestFocus();
      }
    } catch (e, stackTrace) {
      AppLogger.error(
        'CreateReport',
        'Gagal mengambil lokasi GPS (${e.runtimeType})',
        error: e,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      setState(() {
        _isLocationLoading = false;
        _gpsDetectedAt = null;
        _gpsAccuracyMeters = null;
        _showGpsLocationAlert = false;
      });
      showAppSnackBar(context, _mapLocationError(e));
      if (_locationController.text.trim().isEmpty) {
        _locationFocusNode.requestFocus();
      }
    } finally {
      if (mounted && _isLocationLoading) {
        setState(() => _isLocationLoading = false);
      }
    }
  }

  String _mapLocationError(Object error) {
    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    final lower = raw.toLowerCase();
    if (lower.startsWith('gps tidak aktif') ||
        lower.startsWith('izin lokasi ditolak')) {
      return raw;
    }
    if (error is TimeoutException || lower.contains('timeout')) {
      return 'Waktu deteksi GPS habis. Silakan tulis nama gedung atau lantai secara manual.';
    }
    if (lower.contains('disabled')) {
      return 'Layanan lokasi (GPS) belum aktif. Harap nyalakan atau tulis lokasi secara manual.';
    }
    if (lower.contains('denied')) {
      return 'Izin lokasi belum diberikan. Izinkan di pengaturan browser/perangkat atau tulis lokasi secara manual.';
    }
    if (lower.contains('unavailable')) {
      return 'Sinyal GPS tidak tersedia di perangkat atau browser ini. Silakan tulis nama gedung atau lantai secara manual.';
    }
    return 'Lokasi GPS belum dapat dideteksi. Silakan tulis nama gedung atau lantai secara manual.';
  }

  Future<Position> _fetchDevicePosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('GPS tidak aktif. Harap nyalakan GPS perangkat Anda.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Izin lokasi ditolak pengguna.');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception('Izin lokasi ditolak permanen. Ubah di pengaturan HP.');
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (e) {
      if (!kIsWeb &&
          e is! LocationServiceDisabledException &&
          e is! PermissionDeniedException) {
        try {
          final lastKnown = await Geolocator.getLastKnownPosition();
          if (lastKnown != null) return lastKnown;
        } catch (_) {
          // Pertahankan error utama agar pesan ke pengguna tetap akurat.
        }
      }
      rethrow;
    }
  }

  Future<void> _submitForm() async {
    if (_isSubmittingReport) return;
    final invalidFields = _formKey.currentState!.validateGranularly().toList();
    if (invalidFields.isNotEmpty) {
      invalidFields.sort(
        (first, second) =>
            _fieldTop(first.context).compareTo(_fieldTop(second.context)),
      );
      await Scrollable.ensureVisible(
        invalidFields.first.context,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
        alignment: 0.2,
      );
      return;
    }
    setState(() => _isSubmittingReport = true);
    try {
      await _saveReport();
    } catch (error, stackTrace) {
      AppLogger.error(
        'CreateReport',
        'Proses pengiriman laporan gagal',
        error: error,
        stackTrace: stackTrace,
      );
      if (mounted) {
        showAppSnackBar(context, 'Laporan gagal diproses. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _isSubmittingReport = false);
    }
  }

  double _fieldTop(BuildContext fieldContext) {
    final renderObject = fieldContext.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      return renderObject.localToGlobal(Offset.zero).dy;
    }
    return double.infinity;
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  Future<void> _selectEventDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _eventDate.isAfter(now) ? now : _eventDate,
      firstDate: DateTime(2000),
      lastDate: now,
      helpText: 'Pilih tanggal kehilangan atau penemuan',
    );
    if (selected != null && mounted) {
      setState(() => _eventDate = selected);
      _scheduleDraftSave();
    }
  }

  Future<void> _saveReport() async {
    String? imageData;
    try {
      imageData = await _encodeImageAsDataUrl(_imageFile);
    } on FormatException catch (error) {
      if (mounted) showAppSnackBar(context, error.message);
      return;
    }

    // Menyimpan foto (_imageFile), pemilik, dan kontak pelapor ke ReportModel (Issues #7, #10, #11)
    final resolvedCategory = _selectedCategory == _otherCategoryOption
        ? _customCategoryController.text.trim()
        : _selectedCategory;
    final report = ReportModel(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: _titleController.text.trim(),
      category: resolvedCategory,
      location: _locationController.text.trim(),
      description: _descriptionController.text.trim(),
      type: _selectedType,
      status: ReportStatus.active.value,
      imagePath: imageData,
      ownerId: AuthSession.currentUserId,
      reporterName: _reporterNameController.text.trim(),
      contact: _contactController.text.trim(),
      secondaryContact: _secondaryContactController.text.trim(),
      createdAt: DateTime.now(),
      eventDate: _eventDate,
    );

    AppLogger.info(
      'CreateReport',
      'Mengirim laporan baru: "${report.title}" (${report.category})',
    );
    final success = await ref
        .read(createReportProvider.notifier)
        .submitReport(report);
    if (!mounted) return;

    if (success) {
      AppLogger.info(
        'CreateReport',
        'Laporan berhasil disimpan (id: ${report.id})',
      );
      showAppSnackBar(context, 'Laporan Berhasil Dikirim!');
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_draftKey);
      } catch (error) {
        AppLogger.warn(
          'CreateReport',
          'Draf lokal tidak dapat dihapus setelah pengiriman berhasil',
          error,
        );
      }
      if (!mounted) return;
      Navigator.pop(context);
    } else {
      AppLogger.error(
        'CreateReport',
        'Gagal menyimpan laporan (id: ${report.id})',
      );
      final errorMessage = ref.read(createReportProvider).errorMessage;
      showAppSnackBar(
        context,
        errorMessage.isEmpty
            ? 'Gagal menyimpan laporan. Coba lagi.'
            : errorMessage,
      );
    }
  }

  static const int _maxUploadImageBytes = 65 * 1024;
  static const int _maxRawPickBytes = 10 * 1024 * 1024;

  Future<String?> _encodeImageAsDataUrl(XFile? file) async {
    if (file == null) return null;
    try {
      final rawBytes = await file.readAsBytes();
      if (rawBytes.isEmpty) {
        throw const FormatException('Foto kosong atau tidak dapat dibaca.');
      }
      if (rawBytes.length > _maxRawPickBytes) {
        throw const FormatException(
          'Ukuran file foto terlalu besar (maksimal 10 MB). Pilih foto lain.',
        );
      }

      if (rawBytes.length <= _maxUploadImageBytes) {
        final lowerName = file.name.toLowerCase();
        final mimeType = lowerName.endsWith('.png')
            ? 'image/png'
            : lowerName.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';
        final encoded = base64Encode(rawBytes);
        AppLogger.info(
          'CreateReport',
          'Foto siap dikirim (${rawBytes.length} byte mentah, ${encoded.length} karakter Base64)',
        );
        return 'data:$mimeType;base64,$encoded';
      }

      final decoded = img.decodeImage(rawBytes);
      if (decoded == null) {
        throw const FormatException(
          'Format foto tidak didukung untuk kompresi otomatis. Gunakan JPG atau PNG.',
        );
      }
      final oriented = img.bakeOrientation(decoded);

      for (final profile in const [
        (maxDim: 640, quality: 68),
        (maxDim: 560, quality: 58),
        (maxDim: 480, quality: 50),
        (maxDim: 400, quality: 42),
        (maxDim: 360, quality: 34),
        (maxDim: 300, quality: 28),
      ]) {
        final longest = oriented.width > oriented.height
            ? oriented.width
            : oriented.height;
        final processed = longest > profile.maxDim
            ? img.copyResize(
                oriented,
                width: (oriented.width * profile.maxDim / longest)
                    .round()
                    .clamp(1, profile.maxDim),
                height: (oriented.height * profile.maxDim / longest)
                    .round()
                    .clamp(1, profile.maxDim),
                interpolation: img.Interpolation.linear,
              )
            : oriented;
        final compressed = img.encodeJpg(processed, quality: profile.quality);
        if (compressed.length <= _maxUploadImageBytes) {
          final encoded = base64Encode(compressed);
          AppLogger.info(
            'CreateReport',
            'Foto dikompres otomatis (${rawBytes.length} -> ${compressed.length} byte, ${encoded.length} karakter Base64)',
          );
          return 'data:image/jpeg;base64,$encoded';
        }
      }

      throw const FormatException(
        'Foto masih terlalu besar setelah dikompres untuk server. Coba potong atau pilih foto lain.',
      );
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
        'Foto tidak dapat diproses. Coba pilih foto lain.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSubmitting =
        _isSubmittingReport ||
        ref.watch(createReportProvider).status == FormSubmitStatus.submitting;
    final pageBg = PraFindColors.canvasOf(context);

    return Scaffold(
      backgroundColor: pageBg,
      resizeToAvoidBottomInset: true,
      bottomNavigationBar: _buildBottomBar(isSubmitting),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(isSubmitting),
            Expanded(
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  key: const Key('create_report_scroll_view'),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: _buildFormContent(isSubmitting),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(bool isSubmitting) {
    final isDark = PraFindColors.isDark(context);
    final headerBg = isDark ? PraFindColors.darkSurface : PraFindColors.canvas;
    final border = PraFindColors.borderOf(context);
    final ink = PraFindColors.inkOf(context);
    final muted = PraFindColors.mutedOf(context);
    final closeBg = isDark
        ? PraFindColors.darkSurfaceElevated
        : PraFindColors.surface;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: headerBg,
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 652),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Buat Laporan Baru',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                          height: 1.15,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Draf tersimpan otomatis di perangkat • foto tidak disimpan',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.3,
                          color: muted,
                        ),
                      ),
                      if (_draftExists) ...[
                        const SizedBox(height: 4),
                        InkWell(
                          key: const Key('clear_draft_button'),
                          onTap: isSubmitting ? null : _clearDraft,
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Text(
                              'Hapus draf tersimpan',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: PraFindColors.primaryOf(context),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Material(
                  color: closeBg,
                  shape: CircleBorder(side: BorderSide(color: border)),
                  child: InkWell(
                    key: const Key('close_create_report_button'),
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.maybePop(context),
                    child: Tooltip(
                      message: 'Tutup',
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(Icons.close_rounded, size: 20, color: ink),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(bool isSubmitting) {
    final isDark = PraFindColors.isDark(context);
    final barBg = isDark ? PraFindColors.darkSurface : PraFindColors.canvas;
    final border = PraFindColors.borderOf(context);
    final ink = PraFindColors.inkOf(context);
    final primary = PraFindColors.primaryOf(context);

    return Container(
      decoration: BoxDecoration(
        color: barBg,
        border: Border(top: BorderSide(color: border)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 652),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        _titleController,
                        _customCategoryController,
                        _descriptionController,
                        _locationController,
                        _reporterNameController,
                        _contactController,
                      ]),
                      builder: (context, _) {
                        final done = _completedRequiredCount();
                        final total = _requiredFieldCount();
                        final allDone = done == total;
                        return Text(
                          allDone
                              ? 'Semua $total kolom wajib terisi'
                              : '$done dari $total kolom wajib terisi',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: allDone ? primary : ink,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  _buildSubmitButton(isSubmitting),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormContent(bool isSubmitting) {
    final muted = PraFindColors.mutedOf(context);
    final primary = PraFindColors.primaryOf(context);
    final ink = PraFindColors.inkOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildFormProgress(),
        const SizedBox(height: 16),
        _buildTypeToggle(isSubmitting),
        const SizedBox(height: 20),
        _buildFieldLabel('Foto barang (opsional)'),
        _buildPhotoPickerSection(isSubmitting),
        const SizedBox(height: 18),
        _buildFieldLabel('Nama barang'),
        TextFormField(
          key: const Key('title_input'),
          controller: _titleController,
          enabled: !isSubmitting,
          textInputAction: TextInputAction.next,
          style: TextStyle(fontSize: 14.5, color: ink),
          decoration: _buildInputDecoration(
            hintText: 'Contoh: KTM, charger, atau dompet',
          ),
          validator: ReportValidator.validateTitle,
        ),
        const SizedBox(height: 18),
        _buildFieldLabel('Kategori'),
        DropdownButtonFormField<String>(
          key: ValueKey('category_dropdown_$_selectedCategory'),
          initialValue: _selectedCategory,
          dropdownColor: PraFindColors.surfaceOf(context),
          focusColor: Colors.transparent,
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: ink),
          style: TextStyle(fontSize: 14.5, color: ink),
          decoration: _buildInputDecoration(),
          items: _presetCategories
              .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
              .toList(),
          onChanged: isSubmitting
              ? null
              : (val) {
                  if (val == null) return;
                  setState(() {
                    _selectedCategory = val;
                    if (val != _otherCategoryOption) {
                      _customCategoryController.clear();
                    }
                  });
                  _scheduleDraftSave();
                },
        ),
        if (_selectedCategory == _otherCategoryOption) ...[
          const SizedBox(height: 16),
          _buildFieldLabel('Kategori lainnya'),
          TextFormField(
            key: const Key('custom_category_input'),
            controller: _customCategoryController,
            enabled: !isSubmitting,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            style: TextStyle(fontSize: 14.5, color: ink),
            decoration: _buildInputDecoration(
              hintText: 'Contoh: Aksesoris, Botol minum, Tas',
            ),
            validator: (value) {
              if (_selectedCategory != _otherCategoryOption) return null;
              final trimmed = value?.trim() ?? '';
              if (trimmed.isEmpty) {
                return 'Kategori lainnya wajib diisi';
              }
              if (trimmed.length < 2) {
                return 'Kategori minimal 2 karakter';
              }
              if (trimmed.length > 40) {
                return 'Kategori maksimal 40 karakter';
              }
              return null;
            },
          ),
        ],
        const SizedBox(height: 18),
        _buildFieldLabel('Ciri-ciri barang'),
        TextFormField(
          key: const Key('description_input'),
          controller: _descriptionController,
          enabled: !isSubmitting,
          maxLines: 3,
          style: TextStyle(fontSize: 14.5, color: ink),
          decoration: _buildInputDecoration(
            hintText: 'Tambahkan warna, merek, stiker, atau tanda khusus.',
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
          ),
          validator: ReportValidator.validateDescription,
        ),
        const SizedBox(height: 18),
        _buildFieldLabel('Lokasi kejadian'),
        _buildLocationField(isSubmitting),
        const SizedBox(height: 18),
        _buildFieldLabel('Tanggal kejadian'),
        _buildEventDateField(isSubmitting),
        const SizedBox(height: 18),
        _buildFieldLabel('Nama pelapor'),
        TextFormField(
          key: const Key('reporter_name_input'),
          controller: _reporterNameController,
          enabled: !isSubmitting,
          textInputAction: TextInputAction.next,
          style: TextStyle(fontSize: 14.5, color: ink),
          decoration: _buildInputDecoration(hintText: 'Nama lengkap pelapor'),
          validator: ReportValidator.validateReporterName,
        ),
        const SizedBox(height: 18),
        _buildFieldLabel('Email kampus (kontak utama)'),
        TextFormField(
          key: const Key('contact_input'),
          controller: _contactController,
          enabled: !isSubmitting,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          style: TextStyle(fontSize: 14.5, color: ink),
          decoration: _buildInputDecoration(
            hintText: 'nama@student.pradita.ac.id',
            suffixIcon: _campusEmail.isNotEmpty
                ? Icon(Icons.school_outlined, size: 20, color: primary)
                : null,
          ),
          validator: ReportValidator.validateContact,
        ),
        const SizedBox(height: 6),
        Text(
          _campusEmail.isNotEmpty
              ? 'Terisi otomatis dari email kampus aktif. Dapat diubah jika perlu.'
              : 'Isi email kampus, nomor WhatsApp, atau @Instagram aktif.',
          style: TextStyle(fontSize: 12, height: 1.35, color: muted),
        ),
        const SizedBox(height: 18),
        _buildFieldLabel('Kontak alternatif (opsional)'),
        TextFormField(
          key: const Key('secondary_contact_input'),
          controller: _secondaryContactController,
          enabled: !isSubmitting,
          textInputAction: TextInputAction.done,
          style: TextStyle(fontSize: 14.5, color: ink),
          decoration: _buildInputDecoration(
            hintText: 'Mis. nomor WhatsApp atau @Instagram',
          ),
          validator: ReportValidator.validateOptionalContact,
        ),
        const SizedBox(height: 20),
        _buildTipsCard(),
      ],
    );
  }

  Widget _buildFieldLabel(String label) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: PraFindColors.inkOf(context),
      ),
    ),
  );

  InputDecoration _buildInputDecoration({
    String? hintText,
    Widget? suffixIcon,
    EdgeInsetsGeometry contentPadding = const EdgeInsets.symmetric(
      horizontal: 14,
      vertical: 14,
    ),
  }) {
    final isDark = PraFindColors.isDark(context);
    final fill = PraFindColors.surfaceOf(context);
    final borderColor = PraFindColors.borderOf(context);
    final primary = PraFindColors.primaryOf(context);
    final muted = PraFindColors.mutedOf(context);
    final errorColor = isDark ? const Color(0xFFFF8A82) : PraFindColors.red;

    OutlineInputBorder makeBorder(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );

    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(fontSize: 14, color: muted),
      filled: true,
      fillColor: fill,
      hoverColor: Colors.transparent,
      isDense: true,
      contentPadding: contentPadding,
      suffixIcon: suffixIcon,
      border: makeBorder(borderColor),
      enabledBorder: makeBorder(borderColor),
      disabledBorder: makeBorder(borderColor.withValues(alpha: 0.55)),
      focusedBorder: makeBorder(primary, width: 1.4),
      errorBorder: makeBorder(errorColor),
      focusedErrorBorder: makeBorder(errorColor, width: 1.4),
    );
  }

  Widget _buildTypeToggle(bool isSubmitting) {
    final isDark = PraFindColors.isDark(context);
    final trackBg = isDark
        ? PraFindColors.darkSurface
        : PraFindColors.canvasSoft;
    final activeBg = isDark
        ? PraFindColors.darkSurfaceElevated
        : PraFindColors.surface;
    final activeBorder = isDark
        ? PraFindColors.darkBorder
        : PraFindColors.border.withValues(alpha: 0.45);
    final lostFg = isDark ? const Color(0xFFFF8A82) : PraFindColors.red;
    final foundFg = PraFindColors.primaryOf(context);
    final inactiveFg = PraFindColors.mutedOf(context);

    Widget buildOption({
      required Key key,
      required String value,
      required String label,
      required Color activeColor,
    }) {
      final selected = _selectedType == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            elevation: selected && !isDark ? 1 : 0,
            shadowColor: Colors.black.withValues(alpha: 0.08),
            child: InkWell(
              key: key,
              borderRadius: BorderRadius.circular(11),
              onTap: isSubmitting
                  ? null
                  : () {
                      if (_selectedType == value) return;
                      setState(() => _selectedType = value);
                      _scheduleDraftSave();
                    },
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  border: selected ? Border.all(color: activeBorder) : null,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: selected ? activeColor : inactiveFg,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      label: 'Pilih jenis laporan',
      explicitChildNodes: true,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: trackBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            buildOption(
              key: const Key('type_toggle_lost'),
              value: 'LOST',
              label: 'Hilang',
              activeColor: lostFg,
            ),
            const SizedBox(width: 4),
            buildOption(
              key: const Key('type_toggle_found'),
              value: 'FOUND',
              label: 'Ditemukan',
              activeColor: foundFg,
            ),
          ],
        ),
      ),
    );
  }

  int _requiredFieldCount() =>
      _selectedCategory == _otherCategoryOption ? 6 : 5;

  int _completedRequiredCount() => [
    _titleController.text,
    if (_selectedCategory == _otherCategoryOption)
      _customCategoryController.text,
    _descriptionController.text,
    _locationController.text,
    _reporterNameController.text,
    _contactController.text,
  ].where((value) => value.trim().isNotEmpty).length;

  Widget _progressStatusChip(String label, bool done) {
    final isDark = PraFindColors.isDark(context);
    final bg = done
        ? PraFindColors.greenTintOf(context)
        : (isDark ? PraFindColors.darkSurfaceElevated : PraFindColors.canvas);
    final borderColor = done
        ? Colors.transparent
        : PraFindColors.borderOf(context);
    final fg = done
        ? PraFindColors.primaryOf(context)
        : PraFindColors.mutedOf(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (done) ...[
            Icon(Icons.check_rounded, size: 13.5, color: fg),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: done ? FontWeight.w700 : FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormProgress() => AnimatedBuilder(
    animation: Listenable.merge([
      _titleController,
      _customCategoryController,
      _descriptionController,
      _locationController,
      _reporterNameController,
      _contactController,
    ]),
    builder: (context, _) {
      final isDark = PraFindColors.isDark(context);
      final completed = _completedRequiredCount();
      final total = _requiredFieldCount();
      final progress = (completed / total).clamp(0.0, 1.0);
      final cardBg = PraFindColors.surfaceOf(context);
      final trackBg = isDark
          ? PraFindColors.darkBorder
          : PraFindColors.border.withValues(alpha: 0.72);
      final primary = PraFindColors.primaryOf(context);
      final ink = PraFindColors.inkOf(context);

      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: PraFindColors.borderOf(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Kelengkapan laporan',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                ),
                Text(
                  '$completed/$total',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Container(
                height: 7,
                width: double.infinity,
                color: trackBg,
                alignment: Alignment.centerLeft,
                child: AnimatedFractionallySizedBox(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  widthFactor: progress,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: completed == total
                          ? null
                          : LinearGradient(
                              colors: [
                                isDark
                                    ? PraFindColors.darkPrimary
                                    : PraFindColors.blue,
                                PraFindColors.amber,
                              ],
                            ),
                      color: completed == total ? primary : null,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 11),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                _progressStatusChip(
                  'Nama barang',
                  _titleController.text.trim().isNotEmpty,
                ),
                if (_selectedCategory == _otherCategoryOption)
                  _progressStatusChip(
                    'Kategori lainnya',
                    _customCategoryController.text.trim().isNotEmpty,
                  ),
                _progressStatusChip(
                  'Ciri-ciri',
                  _descriptionController.text.trim().isNotEmpty,
                ),
                _progressStatusChip(
                  'Lokasi',
                  _locationController.text.trim().isNotEmpty,
                ),
                _progressStatusChip(
                  'Nama pelapor',
                  _reporterNameController.text.trim().isNotEmpty,
                ),
                _progressStatusChip(
                  'Kontak',
                  _contactController.text.trim().isNotEmpty,
                ),
              ],
            ),
          ],
        ),
      );
    },
  );

  Future<void> _showImageSourceSheet() async {
    final primary = PraFindColors.primaryOf(context);
    final ink = PraFindColors.inkOf(context);
    final muted = PraFindColors.mutedOf(context);

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: PraFindColors.surfaceOf(context),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                'Pilih foto barang',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
            ),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: Icon(Icons.camera_alt_outlined, color: primary),
              title: Text(
                'Ambil dari kamera',
                style: TextStyle(fontWeight: FontWeight.w700, color: ink),
              ),
              subtitle: Text(
                'Foto langsung barang yang hilang atau ditemukan',
                style: TextStyle(fontSize: 12, color: muted),
              ),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: Icon(Icons.photo_library_outlined, color: primary),
              title: Text(
                'Pilih dari galeri',
                style: TextStyle(fontWeight: FontWeight.w700, color: ink),
              ),
              subtitle: Text(
                'JPG, PNG, atau WebP • otomatis dikompres agar ringan',
                style: TextStyle(fontSize: 12, color: muted),
              ),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    await _pickImage(source);
  }

  Widget _buildPhotoPickerSection(bool isSubmitting) {
    final isDark = PraFindColors.isDark(context);
    final primary = PraFindColors.primaryOf(context);
    final border = PraFindColors.borderOf(context);
    final ink = PraFindColors.inkOf(context);
    final muted = PraFindColors.mutedOf(context);
    final redFg = isDark ? const Color(0xFFFFB2AC) : PraFindColors.red;

    if (_imageFile != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: 'Pratinjau foto barang yang dipilih',
            image: true,
            child: Container(
              height: 200,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: kIsWeb
                    ? Image.network(_imageFile!.path, fit: BoxFit.cover)
                    : Image.file(File(_imageFile!.path), fit: BoxFit.cover),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isSubmitting || _isPickingImage
                      ? null
                      : () => _pickImage(ImageSource.camera),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primary,
                    side: BorderSide(color: border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: const Text('Kamera'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isSubmitting || _isPickingImage
                      ? null
                      : () => _pickImage(ImageSource.gallery),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primary,
                    side: BorderSide(color: border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Galeri'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              key: const Key('remove_image_button'),
              onPressed: isSubmitting
                  ? null
                  : () => setState(() => _imageFile = null),
              icon: Icon(Icons.delete_outline, color: redFg, size: 18),
              label: Text('Hapus Foto', style: TextStyle(color: redFg)),
            ),
          ),
        ],
      );
    }

    final boxBg = PraFindColors.surfaceOf(context);

    return Semantics(
      button: true,
      label: 'Ketuk untuk pilih foto barang',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('pick_image_dropzone'),
          borderRadius: BorderRadius.circular(16),
          onTap: isSubmitting || _isPickingImage ? null : _showImageSourceSheet,
          child: CustomPaint(
            painter: _DashedRoundedRectPainter(
              color: border,
              strokeWidth: 1.4,
              radius: 16,
            ),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 132),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
              decoration: BoxDecoration(
                color: boxBg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: _isPickingImage
                  ? Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: primary,
                        ),
                      ),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.camera_alt_outlined,
                          color: primary,
                          size: 30,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Ketuk untuk pilih foto barang',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'JPG, PNG, atau WebP • otomatis dikompres agar ringan',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEventDateField(bool isSubmitting) {
    final ink = PraFindColors.inkOf(context);
    return InkWell(
      key: const Key('event_date_picker'),
      onTap: isSubmitting ? null : _selectEventDate,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: _buildInputDecoration(
          suffixIcon: Icon(Icons.calendar_today_outlined, size: 18, color: ink),
        ),
        child: Text(
          _formatDate(_eventDate),
          style: TextStyle(fontSize: 14.5, color: ink),
        ),
      ),
    );
  }

  Widget _buildLocationField(bool isSubmitting) {
    final isDark = PraFindColors.isDark(context);
    final primary = PraFindColors.primaryOf(context);
    final ink = PraFindColors.inkOf(context);
    final border = PraFindColors.borderOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: _quickLocations.map((loc) {
            final isSelected = _locationController.text.trim() == loc;
            return Material(
              color: isSelected
                  ? PraFindColors.primaryContainerOf(context)
                  : PraFindColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: isSubmitting
                    ? null
                    : () {
                        setState(() {
                          _locationController.text = loc;
                          _locationController.selection =
                              TextSelection.fromPosition(
                                TextPosition(offset: loc.length),
                              );
                          _showGpsLocationAlert = false;
                        });
                        _scheduleDraftSave();
                      },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isSelected
                          ? primary.withValues(alpha: isDark ? 0.55 : 0.35)
                          : border,
                    ),
                  ),
                  child: Text(
                    loc,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: isSelected ? primary : ink,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                key: const Key('location_input'),
                controller: _locationController,
                focusNode: _locationFocusNode,
                enabled: !isSubmitting,
                textInputAction: TextInputAction.next,
                style: TextStyle(fontSize: 14.5, color: ink),
                onChanged: (value) {
                  setState(() {
                    if (_showGpsLocationAlert && value.trim().isNotEmpty) {
                      _showGpsLocationAlert = false;
                    }
                  });
                },
                decoration: _buildInputDecoration(
                  hintText: 'Contoh: Gedung B Lt. 2 dekat lift',
                ),
                validator: (value) {
                  final error = ReportValidator.validateLocation(value);
                  if (error != null) return error;
                  if (value!.trim() == _legacyGpsPlaceholder) {
                    return 'Wajib isi nama gedung, lantai, atau ruangan secara spesifik';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 48,
              child: Tooltip(
                message: _gpsDetectedAt != null
                    ? 'Sinyal GPS terdeteksi (${_formatGpsTime(_gpsDetectedAt!)}) • ketuk untuk cek ulang'
                    : 'Cek sinyal GPS saat ini',
                child: Material(
                  color: _gpsDetectedAt != null
                      ? primary.withValues(alpha: isDark ? 0.22 : 0.14)
                      : PraFindColors.greenTintOf(context),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: primary.withValues(
                        alpha: _gpsDetectedAt != null
                            ? (isDark ? 0.72 : 0.55)
                            : (isDark ? 0.35 : 0.22),
                      ),
                      width: _gpsDetectedAt != null ? 1.2 : 1,
                    ),
                  ),
                  child: InkWell(
                    key: const Key('gps_location_button'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: _isLocationLoading || isSubmitting
                        ? null
                        : _getCurrentLocation,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_isLocationLoading)
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: primary,
                              ),
                            )
                          else
                            Icon(
                              _gpsDetectedAt != null
                                  ? Icons.check_circle_rounded
                                  : Icons.my_location_rounded,
                              size: 17,
                              color: primary,
                            ),
                          const SizedBox(width: 6),
                          Text(
                            'GPS',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_showGpsLocationAlert) ...[
          Container(
            key: const Key('gps_location_inline_alert'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: PraFindColors.amber.withValues(
                alpha: isDark ? 0.16 : 0.12,
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: PraFindColors.amber.withValues(
                  alpha: isDark ? 0.50 : 0.45,
                ),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: isDark ? PraFindColors.amber : PraFindColors.ink,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sinyal GPS terdeteksi (${_gpsStatusMeta()}). Wajib isi detail lokasi (mis. Gedung B Lt. 2 dekat lift);.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? const Color(0xFFFFE6A8)
                          : PraFindColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ] else if (_gpsDetectedAt != null &&
            _locationController.text.trim().isNotEmpty) ...[
          Container(
            key: const Key('gps_location_detected_banner'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: PraFindColors.greenTintOf(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: primary.withValues(alpha: isDark ? 0.45 : 0.30),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.check_circle_rounded, size: 18, color: primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sinyal GPS terdeteksi (${_gpsStatusMeta()}). Teks lokasi Anda tetap dipakai—koordinat tidak disimpan ke laporan.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              'Tombol GPS hanya mengecek sinyal perangkat dan tidak mengisi teks lokasi otomatis.',
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                color: PraFindColors.mutedOf(context),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTipsCard() {
    final isDark = PraFindColors.isDark(context);
    final fg = isDark ? const Color(0xFFFFE6A8) : const Color(0xFF7A5311);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: PraFindColors.amberTintOf(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: PraFindColors.amber.withValues(alpha: isDark ? 0.38 : 0.30),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const PraFindMascotBadge(size: 46, circular: true, showRing: false),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Tips PraFind: cantumkan warna, merek, dan patokan ruangan agar barang cepat dikenali.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton(bool isSubmitting) {
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    return ElevatedButton(
      key: const Key('submit_button'),
      onPressed: isSubmitting ? null : _submitForm,
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      child: isSubmitting
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: onPrimary,
                  ),
                ),
                const SizedBox(width: 10),
                const Text('Menyimpan...'),
              ],
            )
          : const Text(
              'Kirim Laporan',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
    );
  }
}

class _DashedRoundedRectPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double radius;
  static const double _dashLength = 6;
  static const double _gapLength = 5;

  const _DashedRoundedRectPainter({
    required this.color,
    this.strokeWidth = 1.4,
    this.radius = 16,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = distance + _dashLength;
        canvas.drawPath(
          metric.extractPath(
            distance,
            next < metric.length ? next : metric.length,
          ),
          paint,
        );
        distance = next + _gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.radius != radius;
}
