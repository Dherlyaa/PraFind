import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/prafind_brand.dart';
import '../../domain/report_model.dart';
import '../../domain/report_validator.dart';
import '../providers/report_list_provider.dart';

class EditReportPage extends ConsumerStatefulWidget {
  final ReportModel report;
  const EditReportPage({super.key, required this.report});

  @override
  ConsumerState<EditReportPage> createState() => _EditReportPageState();
}

class _EditReportPageState extends ConsumerState<EditReportPage> {
  static const List<String> _quickLocations = [
    'Perpustakaan',
    'Kantin',
    'Gedung B Lt. 2',
    'Parkiran Basement',
    'Lobby Utama',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _description;
  late final TextEditingController _contact;
  late final TextEditingController _secondaryContact;
  late String _category;
  late DateTime _eventDate;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.report.title);
    _location = TextEditingController(text: widget.report.location);
    _description = TextEditingController(text: widget.report.description);
    _contact = TextEditingController(text: widget.report.contact);
    _secondaryContact = TextEditingController(
      text: widget.report.secondaryContact,
    );
    _category = widget.report.category;
    _eventDate = widget.report.eventDate;
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _description.dispose();
    _contact.dispose();
    _secondaryContact.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(reportListProvider.notifier)
          .updateReport(
            widget.report.copyWith(
              title: _title.text.trim(),
              location: _location.text.trim(),
              description: _description.text.trim(),
              category: _category,
              eventDate: _eventDate,
              contact: _contact.text.trim(),
              secondaryContact: _secondaryContact.text.trim(),
            ),
          );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Perubahan gagal disimpan: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _chooseEventDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _eventDate.isAfter(now) ? now : _eventDate,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (picked != null && mounted) setState(() => _eventDate = picked);
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  @override
  Widget build(BuildContext context) {
    final categories = <String>{
      'Elektronik',
      'Dokumen',
      'Kunci',
      'Pakaian',
      _category,
    }.toList();
    final pageBg = PraFindColors.canvasOf(context);

    return Scaffold(
      backgroundColor: pageBg,
      resizeToAvoidBottomInset: true,
      bottomNavigationBar: _buildBottomBar(),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: _buildFormContent(categories),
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

  Widget _buildHeader() {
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
                        'Edit Laporan',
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
                        'Pastikan ciri barang, lokasi, dan kontak tetap akurat.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.3,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Material(
                  color: closeBg,
                  shape: CircleBorder(side: BorderSide(color: border)),
                  child: InkWell(
                    key: const Key('close_edit_report_button'),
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

  Widget _buildBottomBar() {
    final isDark = PraFindColors.isDark(context);
    final barBg = isDark ? PraFindColors.darkSurface : PraFindColors.canvas;
    final border = PraFindColors.borderOf(context);
    final muted = PraFindColors.mutedOf(context);
    final onPrimary = Theme.of(context).colorScheme.onPrimary;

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
                    child: Text(
                      'Periksa kembali sebelum menyimpan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    key: const Key('save_edit_button'),
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 13,
                      ),
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: _saving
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
                            'Simpan perubahan',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusStrip() {
    final isLost = widget.report.type.toUpperCase() == 'LOST';
    final isActive = widget.report.isActive;
    final muted = PraFindColors.mutedOf(context);
    final ink = PraFindColors.inkOf(context);
    final bg = PraFindColors.surfaceOf(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PraFindColors.borderOf(context)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Status laporan saat ini',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              PraFindStatusPill(
                label: isLost ? 'Hilang' : 'Ditemukan',
                color: isLost ? PraFindColors.red : PraFindColors.green,
                compact: true,
              ),
              PraFindStatusPill(
                label: isActive ? 'Aktif' : 'Selesai',
                color: isActive ? PraFindColors.primaryOf(context) : muted,
                compact: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFormContent(List<String> categories) {
    final isDark = PraFindColors.isDark(context);
    final ink = PraFindColors.inkOf(context);
    final primary = PraFindColors.primaryOf(context);
    final border = PraFindColors.borderOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStatusStrip(),
        const SizedBox(height: 18),
        _buildFieldLabel('Nama barang'),
        TextFormField(
          controller: _title,
          enabled: !_saving,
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
          initialValue: _category,
          dropdownColor: PraFindColors.surfaceOf(context),
          focusColor: Colors.transparent,
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: ink),
          style: TextStyle(fontSize: 14.5, color: ink),
          decoration: _buildInputDecoration(),
          items: categories
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          onChanged: _saving
              ? null
              : (value) {
                  if (value != null) {
                    setState(() => _category = value);
                  }
                },
        ),
        const SizedBox(height: 18),
        _buildFieldLabel('Ciri-ciri barang'),
        TextFormField(
          controller: _description,
          enabled: !_saving,
          maxLines: 4,
          style: TextStyle(fontSize: 14.5, color: ink),
          decoration: _buildInputDecoration(
            hintText: 'Tambahkan warna, merek, stiker, atau tanda khusus.',
          ),
          validator: ReportValidator.validateDescription,
        ),
        const SizedBox(height: 18),
        _buildFieldLabel('Lokasi kejadian'),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: _quickLocations.map((loc) {
            final isSelected = _location.text.trim() == loc;
            return Material(
              color: isSelected
                  ? PraFindColors.primaryContainerOf(context)
                  : PraFindColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: _saving
                    ? null
                    : () {
                        setState(() {
                          _location.text = loc;
                          _location.selection = TextSelection.fromPosition(
                            TextPosition(offset: loc.length),
                          );
                        });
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
        TextFormField(
          controller: _location,
          enabled: !_saving,
          textInputAction: TextInputAction.next,
          style: TextStyle(fontSize: 14.5, color: ink),
          onChanged: (_) => setState(() {}),
          decoration: _buildInputDecoration(
            hintText: 'Contoh: Gedung B Lt. 2 dekat lift',
          ),
          validator: ReportValidator.validateLocation,
        ),
        const SizedBox(height: 18),
        _buildFieldLabel('Tanggal kejadian'),
        InkWell(
          onTap: _saving ? null : _chooseEventDate,
          borderRadius: BorderRadius.circular(14),
          child: InputDecorator(
            decoration: _buildInputDecoration(
              suffixIcon: Icon(
                Icons.calendar_today_outlined,
                size: 18,
                color: ink,
              ),
            ),
            child: Text(
              _formatDate(_eventDate),
              style: TextStyle(fontSize: 14.5, color: ink),
            ),
          ),
        ),
        const SizedBox(height: 18),
        _buildFieldLabel('Kontak utama'),
        TextFormField(
          controller: _contact,
          enabled: !_saving,
          textInputAction: TextInputAction.next,
          style: TextStyle(fontSize: 14.5, color: ink),
          decoration: _buildInputDecoration(
            hintText: 'Nomor WhatsApp, email, atau @Instagram',
          ),
          validator: ReportValidator.validateContact,
        ),
        const SizedBox(height: 18),
        _buildFieldLabel('Kontak alternatif (opsional)'),
        TextFormField(
          controller: _secondaryContact,
          enabled: !_saving,
          textInputAction: TextInputAction.done,
          style: TextStyle(fontSize: 14.5, color: ink),
          decoration: _buildInputDecoration(
            hintText: 'Nomor WhatsApp, email, atau @Instagram',
          ),
          validator: ReportValidator.validateOptionalContact,
        ),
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
}
