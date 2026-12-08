import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/utils/app_logger.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/snackbar_helper.dart';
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
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _reporterNameController =
      TextEditingController(text: AuthSession.currentUserName);
  final _contactController = TextEditingController();
  final _picker = ImagePicker();

  String _selectedType = 'LOST';
  String _selectedCategory = 'Elektronik';
  DateTime _eventDate = DateTime.now();
  XFile? _imageFile;
  bool _isLocationLoading = false;
  bool _isPickingImage = false;

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    _reporterNameController.dispose();
    _contactController.dispose();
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
            'CreateReport', 'Gambar berhasil dipilih: ${pickedFile.name}');
        setState(() => _imageFile = pickedFile);
      } else {
        AppLogger.info(
            'CreateReport', 'Pengambilan gambar dibatalkan pengguna');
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
      setState(() {
        _locationController.text =
            'Area (${position.latitude.toStringAsFixed(2)}, ${position.longitude.toStringAsFixed(2)})';
      });
    } catch (e, stackTrace) {
      AppLogger.error(
        'CreateReport',
        'Gagal mengambil lokasi GPS',
        error: e,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      showAppSnackBar(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLocationLoading = false);
    }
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

    return Geolocator.getCurrentPosition();
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Periksa laporanmu'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _previewRow('Jenis',
                  _selectedType == 'LOST' ? 'Kehilangan' : 'Ditemukan'),
              _previewRow('Barang', _titleController.text.trim()),
              _previewRow('Kategori', _selectedCategory),
              _previewRow('Lokasi', _locationController.text.trim()),
              _previewRow('Tanggal kejadian', _formatDate(_eventDate)),
              _previewRow('Pelapor', _reporterNameController.text.trim()),
              _previewRow('Kontak', _contactController.text.trim()),
              if (_imageFile != null) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image(
                    image: kIsWeb
                        ? NetworkImage(_imageFile!.path)
                        : FileImage(File(_imageFile!.path)) as ImageProvider,
                    height: 140,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Perbaiki'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.send_rounded),
            label: const Text('Kirim laporan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _saveReport();
  }

  Widget _previewRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
                width: 112,
                child:
                    Text(label, style: const TextStyle(color: Colors.black54))),
            Expanded(
                child: Text(value,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
          ],
        ),
      );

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
    if (selected != null && mounted) setState(() => _eventDate = selected);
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
    final report = ReportModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: _titleController.text.trim(),
      category: _selectedCategory,
      location: _locationController.text.trim(),
      description: _descriptionController.text.trim(),
      type: _selectedType,
      status: ReportStatus.active.value,
      imagePath: imageData,
      ownerId: AuthSession.currentUserId,
      reporterName: _reporterNameController.text.trim(),
      contact: _contactController.text.trim(),
      createdAt: DateTime.now(),
      eventDate: _eventDate,
    );

    AppLogger.info(
      'CreateReport',
      'Mengirim laporan baru: "${report.title}" (${report.category})',
    );
    final success =
        await ref.read(createReportProvider.notifier).submitReport(report);
    if (!mounted) return;

    if (success) {
      AppLogger.info(
          'CreateReport', 'Laporan berhasil disimpan (id: ${report.id})');
      showAppSnackBar(context, 'Laporan Berhasil Dikirim!');
      Navigator.pop(context);
    } else {
      AppLogger.error(
          'CreateReport', 'Gagal menyimpan laporan (id: ${report.id})');
      final errorMessage = ref.read(createReportProvider).errorMessage;
      showAppSnackBar(
        context,
        errorMessage.isEmpty
            ? 'Gagal menyimpan laporan. Coba lagi.'
            : errorMessage,
      );
    }
  }

  Future<String?> _encodeImageAsDataUrl(XFile? file) async {
    if (file == null) return null;
    try {
      final rawBytes = await file.readAsBytes();
      if (rawBytes.isEmpty) {
        throw const FormatException('Foto kosong atau tidak dapat dibaca.');
      }

      if (rawBytes.length > 350 * 1024) {
        throw const FormatException(
            'Foto masih terlalu besar (maksimal 350 KB). Pilih atau potong foto lain.');
      }
      final lowerName = file.name.toLowerCase();
      final mimeType = lowerName.endsWith('.png')
          ? 'image/png'
          : lowerName.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';
      return 'data:$mimeType;base64,${base64Encode(rawBytes)}';
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
          'Foto tidak dapat diproses. Coba pilih foto lain.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSubmitting =
        ref.watch(createReportProvider).status == FormSubmitStatus.submitting;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(title: const Text('Buat Laporan Baru')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWideScreen = constraints.maxWidth >= 700;

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.all(16.0),
                    child: isWideScreen
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                  flex: 3,
                                  child: _buildFormInputs(isSubmitting)),
                              const SizedBox(width: 32),
                              Expanded(
                                  flex: 2,
                                  child: _buildFormActions(isSubmitting)),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildFormInputs(isSubmitting),
                              const SizedBox(height: 24),
                              _buildFormActions(isSubmitting),
                            ],
                          ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFormInputs(bool isSubmitting) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'LOST', label: Text('Kehilangan (LOST)')),
            ButtonSegment(value: 'FOUND', label: Text('Menemukan (FOUND)')),
          ],
          selected: {_selectedType},
          onSelectionChanged: isSubmitting
              ? null
              : (selection) => setState(() => _selectedType = selection.first),
        ),
        const SizedBox(height: 16),
        _sectionCard(
          title: 'Detail barang',
          subtitle: 'Ceritakan barang yang hilang atau ditemukan.',
          child: Column(children: [
            TextFormField(
              key: const Key('title_input'),
              controller: _titleController,
              enabled: !isSubmitting,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Nama barang',
                helperText: 'Contoh: KTM, charger, atau dompet',
              ),
              validator: ReportValidator.validateTitle,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: ['Elektronik', 'Dokumen', 'Kunci', 'Pakaian']
                  .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                  .toList(),
              onChanged: isSubmitting
                  ? null
                  : (val) => setState(() => _selectedCategory = val!),
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('description_input'),
              controller: _descriptionController,
              enabled: !isSubmitting,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Ciri-ciri barang',
                helperText: 'Tambahkan warna, merek, atau tanda khusus.',
              ),
              validator: ReportValidator.validateDescription,
            ),
          ]),
        ),
        const SizedBox(height: 14),
        _sectionCard(
          title: 'Lokasi & tanggal',
          subtitle: 'Kapan dan di mana barang terakhir terlihat?',
          child: Column(children: [
            _buildLocationField(isSubmitting),
            const SizedBox(height: 14),
            _buildEventDateField(isSubmitting),
          ]),
        ),
        const SizedBox(height: 14),
        _sectionCard(
          title: 'Kontak pelapor',
          subtitle: 'Kontak ini ditampilkan agar pemilik dapat menghubungi.',
          child: Column(children: [
            TextFormField(
              key: const Key('reporter_name_input'),
              controller: _reporterNameController,
              enabled: !isSubmitting,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Nama pelapor'),
              validator: ReportValidator.validateReporterName,
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('contact_input'),
              controller: _contactController,
              enabled: !isSubmitting,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'WhatsApp, email, atau @Instagram',
                helperText:
                    'Contoh: 081234567890 atau nama@student.pradita.ac.id',
              ),
              validator: ReportValidator.validateContact,
            ),
          ]),
        ),
      ],
    );
  }

  Widget _sectionCard(
          {required String title,
          required String subtitle,
          required Widget child}) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: PraFindColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: PraFindColors.ink)),
          const SizedBox(height: 4),
          Text(subtitle,
              style: const TextStyle(color: PraFindColors.muted, fontSize: 12)),
          const SizedBox(height: 16),
          child,
        ]),
      );

  Widget _buildEventDateField(bool isSubmitting) => InkWell(
        key: const Key('event_date_picker'),
        onTap: isSubmitting ? null : _selectEventDate,
        borderRadius: BorderRadius.circular(16),
        child: InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Tanggal kejadian',
            prefixIcon: Icon(Icons.calendar_month_outlined),
            helperText: 'Pilih tanggal barang hilang atau ditemukan.',
          ),
          child: Row(children: [
            Expanded(child: Text(_formatDate(_eventDate))),
            const Icon(Icons.edit_calendar_outlined, size: 20),
          ]),
        ),
      );

  Widget _buildLocationField(bool isSubmitting) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextFormField(
            key: const Key('location_input'),
            controller: _locationController,
            enabled: !isSubmitting,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Lokasi Kejadian',
              helperText:
                  'Lokasi GPS hanya perkiraan; tambahkan nama gedung atau lantai.',
              border: OutlineInputBorder(),
            ),
            validator: ReportValidator.validateLocation,
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(top: 4.0),
          child: IconButton.filledTonal(
            onPressed:
                _isLocationLoading || isSubmitting ? null : _getCurrentLocation,
            icon: _isLocationLoading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.my_location),
            tooltip: 'Gunakan lokasi saat ini',
          ),
        ),
      ],
    );
  }

  Widget _buildFormActions(bool isSubmitting) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildImagePreview(),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            TextButton.icon(
              onPressed: isSubmitting || _isPickingImage
                  ? null
                  : () => _pickImage(ImageSource.camera),
              icon: const Icon(Icons.camera_alt),
              label: const Text('Kamera'),
            ),
            TextButton.icon(
              onPressed: isSubmitting || _isPickingImage
                  ? null
                  : () => _pickImage(ImageSource.gallery),
              icon: const Icon(Icons.photo),
              label: const Text('Galeri'),
            ),
            if (_imageFile != null)
              TextButton.icon(
                key: const Key('remove_image_button'),
                onPressed: isSubmitting
                    ? null
                    : () => setState(() => _imageFile = null),
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                label: const Text('Hapus Foto',
                    style: TextStyle(color: Colors.red)),
              ),
          ],
        ),
        const SizedBox(height: 24),
        _buildSubmitButton(isSubmitting),
      ],
    );
  }

  Widget _buildImagePreview() {
    return Container(
      height: 180,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey),
        borderRadius: BorderRadius.circular(8),
      ),
      child: _imageFile != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: kIsWeb
                  ? Image.network(_imageFile!.path, fit: BoxFit.cover)
                  : Image.file(File(_imageFile!.path), fit: BoxFit.cover),
            )
          : const Center(child: Text('Belum ada foto yang dipilih')),
    );
  }

  Widget _buildSubmitButton(bool isSubmitting) {
    return ElevatedButton(
      key: const Key('submit_button'),
      onPressed: isSubmitting ? null : _submitForm,
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
        minimumSize: const Size.fromHeight(48),
      ),
      child: isSubmitting
          ? const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                ),
                SizedBox(width: 12),
                Text('Menyimpan...'),
              ],
            )
          : const Text('Kirim Laporan'),
    );
  }
}
