import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Laporan')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Nama barang'),
              validator: ReportValidator.validateTitle,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value != null) setState(() => _category = value);
                    },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _location,
              decoration: const InputDecoration(labelText: 'Lokasi'),
              validator: ReportValidator.validateLocation,
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _saving ? null : _chooseEventDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Tanggal kejadian',
                  prefixIcon: Icon(Icons.calendar_month_outlined),
                ),
                child: Text(_formatDate(_eventDate)),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Deskripsi'),
              validator: ReportValidator.validateDescription,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _contact,
              decoration: const InputDecoration(
                labelText: 'Kontak utama',
                hintText: 'Nomor WhatsApp, email, atau @Instagram',
              ),
              validator: ReportValidator.validateContact,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _secondaryContact,
              decoration: const InputDecoration(
                labelText: 'Kontak alternatif (opsional)',
                hintText: 'Nomor WhatsApp, email, atau @Instagram',
              ),
              validator: ReportValidator.validateOptionalContact,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Menyimpan…' : 'Simpan perubahan'),
            ),
          ],
        ),
      ),
    );
  }
}
