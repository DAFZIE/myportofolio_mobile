import 'package:material_ui/material_ui.dart';

import '../models/education.dart';

class EducationDetailScreen extends StatelessWidget {
  const EducationDetailScreen({required this.education, super.key});
  final Education education;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(education.title)),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            education.title,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
          Text(education.description),
          const SizedBox(height: 16),
          Text('Jenjang: ${education.level}'),
          Text('Tanggal mulai: ${education.startedAt.toLocal()}'),
          Text(
            'Tanggal selesai: ${education.endedAt?.toLocal().toString() ?? 'Masih berlangsung'}',
          ),
          const SizedBox(height: 16),
          SelectableText('ID: ${education.id ?? '-'}'),
          Text('Jumlah bintang: ${education.starCount}'),
          Text('Dibintangi: ${education.isStarred ? 'Ya' : 'Tidak'}'),
          Text(
            'Dibintangi oleh: ${education.starredByNames.isEmpty ? '-' : education.starredByNames}',
          ),
        ],
      ),
    ),
  );
}
