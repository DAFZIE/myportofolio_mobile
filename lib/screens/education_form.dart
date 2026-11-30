import 'package:html/parser.dart' show parseFragment;
import 'package:material_ui/material_ui.dart';

import '../widgets/left_drawer.dart';

import 'package:provider/provider.dart';

import '../models/education.dart';
import '../services/api_client.dart';
import '../services/auth_state.dart';
import '../widgets/auth_guard.dart';
import 'education_list_screen.dart';

/// Mengikuti field EducationForm pada main/forms.py portofolio Django.
class EducationFormPage extends StatefulWidget {
  const EducationFormPage({super.key});

  @override
  State<EducationFormPage> createState() => _EducationFormPageState();
}

class _EducationFormPageState extends State<EducationFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _startText = TextEditingController();
  final _endText = TextEditingController();
  DateTime? _startedAt;
  DateTime? _endedAt;
  String? _level;
  bool _saving = false;

  static const _levels = ['SD', 'SMP', 'SMA', 'S1', 'S2', 'S3'];

  // Ini normalisasi input teks, bukan pengganti validasi keamanan di server.
  String _cleanText(String value) => (parseFragment(value).text ?? '').trim();

  String? _validateText(String? value, String label, {int? maxLength}) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) return '$label wajib diisi.';
    // ModelForm memeriksa panjang sebelum clean_title menghapus tag HTML.
    if (maxLength != null && raw.runes.length > maxLength) {
      return '$label maksimal $maxLength karakter.';
    }
    if (_cleanText(raw).isEmpty) {
      return '$label tidak boleh hanya berisi tag HTML.';
    }
    return null;
  }

  String _formatDateTime(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year.toString().padLeft(4, '0')} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final initial =
        (isStart ? _startedAt : _endedAt) ?? _startedAt ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    final selected = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (isStart) {
        _startedAt = selected;
        _startText.text = _formatDateTime(selected);
      } else {
        _endedAt = selected;
        _endText.text = _formatDateTime(selected);
      }
    });
  }

  Widget _dateField({required bool isStart}) {
    return TextFormField(
      key: ValueKey(isStart ? 'started_at' : 'ended_at'),
      controller: isStart ? _startText : _endText,
      readOnly: true,
      onTap: () => _pickDateTime(isStart: isStart),
      decoration: InputDecoration(
        labelText: isStart
            ? 'Tanggal Mulai Pendidikan'
            : 'Tanggal Selesai Pendidikan',
        helperText: isStart
            ? 'Pilih tanggal dan waktu mulai.'
            : 'Opsional; kosong berarti masih berlangsung.',
        helperMaxLines: 2,
        prefixIcon: const Icon(Icons.calendar_today),
        suffixIcon: !isStart && _endedAt != null
            ? IconButton(
                tooltip: 'Hapus tanggal selesai',
                icon: const Icon(Icons.clear),
                onPressed: () => setState(() {
                  _endedAt = null;
                  _endText.clear();
                }),
              )
            : null,
      ),
      validator: (_) {
        if (isStart && _startedAt == null) return 'Tanggal mulai wajib diisi.';
        if (!isStart &&
            _endedAt != null &&
            _startedAt != null &&
            _endedAt!.isBefore(_startedAt!)) {
          return 'Tanggal selesai tidak boleh sebelum tanggal mulai.';
        }
        return null;
      },
    );
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      if (!await ensureLoggedIn(context) || !mounted) return;
      final token = context.read<AuthState>().token;
      if (token == null) return;
      final education = Education(
        title: _cleanText(_title.text),
        description: _cleanText(_description.text),
        level: _level!,
        startedAt: _startedAt!.toUtc(),
        endedAt: _endedAt?.toUtc(),
      );
      await context.read<ApiClient>().createEducation(education, token: token);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Pendidikan berhasil disimpan'),
          content: Text('${education.title} telah disimpan ke database.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Lihat Pendidikan'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(builder: (_) => const EducationListScreen()),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        try {
          await context.read<AuthState>().logout();
        } catch (_) {}
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Sesi berakhir. Login kembali, lalu tekan Simpan untuk mencoba lagi.',
            ),
          ),
        );
        await ensureLoggedIn(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${error.message} (${error.statusCode})')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tidak dapat menyimpan pendidikan. Periksa koneksi dan coba lagi.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _startText.dispose();
    _endText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      drawer: const LeftDrawer(),
      appBar: AppBar(
        title: const Text('Tambah Pendidikan'),
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Form(
                key: _formKey,
                child: AbsorbPointer(
                  absorbing: _saving,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Lengkapi riwayat pendidikan. Tanggal selesai boleh dikosongkan jika pendidikan masih berlangsung.',
                      ),
                      const SizedBox(height: 24),
                      TextFormField(
                        key: const ValueKey('title'),
                        controller: _title,
                        decoration: const InputDecoration(
                          labelText: 'Nama Pendidikan',
                          hintText: 'Nama Sekolah/Universitasmu',
                          helperText: 'Maksimal 255 karakter.',
                        ),
                        textCapitalization: TextCapitalization.words,
                        validator: (value) => _validateText(
                          value,
                          'Nama pendidikan',
                          maxLength: 255,
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        key: const ValueKey('description'),
                        controller: _description,
                        decoration: const InputDecoration(
                          labelText: 'Deskripsi Pendidikan',
                          hintText: 'Deskripsi Jenjang Pendidikanmu',
                        ),
                        minLines: 3,
                        maxLines: 6,
                        keyboardType: TextInputType.multiline,
                        validator: (value) =>
                            _validateText(value, 'Deskripsi pendidikan'),
                      ),
                      const SizedBox(height: 20),
                      DropdownButtonFormField<String>(
                        key: const ValueKey('level'),
                        decoration: const InputDecoration(
                          labelText: 'Jenjang Pendidikan',
                        ),
                        isExpanded: true,
                        items: _levels
                            .map(
                              (level) => DropdownMenuItem(
                                value: level,
                                child: Text(level),
                              ),
                            )
                            .toList(),
                        onChanged: (value) => _level = value,
                        validator: (value) => _levels.contains(value)
                            ? null
                            : 'Pilih jenjang pendidikan.',
                      ),
                      const SizedBox(height: 20),
                      _dateField(isStart: true),
                      const SizedBox(height: 20),
                      _dateField(isStart: false),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.save),
                        label: Text(_saving ? 'Menyimpan...' : 'Simpan'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
