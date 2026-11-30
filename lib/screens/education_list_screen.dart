import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/education.dart';
import '../services/api_client.dart';
import '../widgets/left_drawer.dart';
import 'education_detail_screen.dart';

class EducationListScreen extends StatefulWidget {
  const EducationListScreen({super.key});
  @override
  State<EducationListScreen> createState() => _EducationListScreenState();
}

class _EducationListScreenState extends State<EducationListScreen> {
  late Future<List<Education>> _educationsFuture;

  @override
  void initState() {
    super.initState();
    _educationsFuture = context.read<ApiClient>().getEducations();
  }

  Future<void> _reload() async {
    final future = context.read<ApiClient>().getEducations();
    setState(() {
      _educationsFuture = future;
    });
    // FutureBuilder renders errors, including pull-to-refresh failures.
    try {
      await future;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Daftar Pendidikan')),
    drawer: const LeftDrawer(),
    body: FutureBuilder<List<Education>>(
      future: _educationsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Gagal memuat pendidikan. Periksa koneksi Anda.'),
                ElevatedButton.icon(
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          );
        }
        final educations = snapshot.data ?? const <Education>[];
        return RefreshIndicator(
          onRefresh: _reload,
          child: educations.isEmpty
              ? LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: SizedBox(
                      height: constraints.maxHeight,
                      child: const Center(child: Text('Belum ada pendidikan.')),
                    ),
                  ),
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: educations.length,
                  itemBuilder: (context, index) {
                    final education = educations[index];
                    return Card(
                      child: ListTile(
                        title: Text(education.title),
                        subtitle: Text(
                          '${education.level}\n${education.description}',
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                EducationDetailScreen(education: education),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    ),
  );
}
