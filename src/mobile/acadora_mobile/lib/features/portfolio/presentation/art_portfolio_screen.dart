import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/portfolio_repository.dart';
import '../../../../core/jalali_utils.dart';

final portfolioControllerProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final repo = ref.watch(portfolioRepositoryProvider);
  final artworks = await repo.getStudentArtworks('std-101');
  final certs = await repo.getCertificates('std-101');
  return {
    'artworks': artworks.isSuccess ? artworks.value : <ArtPieceModel>[],
    'certificates': certs.isSuccess ? certs.value : <BilingualCertificateModel>[],
  };
});

class ArtPortfolioScreen extends ConsumerStatefulWidget {
  const ArtPortfolioScreen({super.key});

  @override
  ConsumerState<ArtPortfolioScreen> createState() => _ArtPortfolioScreenState();
}

class _ArtPortfolioScreenState extends ConsumerState<ArtPortfolioScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final portfolioAsync = ref.watch(portfolioControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('پورتفولیو و مدارک رسمی'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.palette), text: 'گالری آثار هنرجو'),
            Tab(icon: Icon(Icons.workspace_premium), text: 'گواهینامه‌های دوزبانه'),
          ],
        ),
      ),
      body: portfolioAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('خطا در بارگذاری: $err')),
        data: (data) {
          final artworks = data['artworks'] as List<ArtPieceModel>;
          final certificates = data['certificates'] as List<BilingualCertificateModel>;

          return TabBarView(
            controller: _tabController,
            children: [
              // Tab 1: Art Gallery
              _buildArtGalleryTab(artworks, theme),

              // Tab 2: Bilingual Certificates
              _buildCertificatesTab(certificates, theme),
            ],
          );
        },
      ),
    );
  }

  Widget _buildArtGalleryTab(List<ArtPieceModel> artworks, ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Consent & Share Banner
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF0D9488).withOpacity(0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF0D9488).withOpacity(0.3)),
          ),
          child: Row(
            children: [
              const Icon(Icons.verified_user, color: Color(0xFF0D9488), size: 22),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'رضایت‌نامه انتشار عمومی پورتفولیو توسط اولیا تایید شده است.',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('لینک پورتفولیو در کلیپ‌بورد کپی شد')),
                  );
                },
                icon: const Icon(Icons.share, size: 14),
                label: const Text('اشتراک‌گذاری', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.85,
          ),
          itemCount: artworks.length,
          itemBuilder: (context, index) {
            final art = artworks[index];
            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(Icons.brush, size: 48, color: Colors.white38),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          art.title,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(art.medium, style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(art.createdAtJalali, style: const TextStyle(fontSize: 9, color: Colors.grey)),
                            Row(
                              children: [
                                const Icon(Icons.favorite, size: 14, color: Colors.red),
                                const SizedBox(width: 4),
                                Text(JalaliUtils.toPersianDigits(art.likesCount.toString()), style: const TextStyle(fontSize: 10)),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildCertificatesTab(List<BilingualCertificateModel> certificates, ThemeData theme) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: certificates.length,
      itemBuilder: (context, index) {
        final cert = certificates[index];

        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Colors.amber, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Certificate Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Icon(Icons.school, color: Color(0xFF0D9488), size: 32),
                    Text(
                      cert.certificateNumber,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                    const Icon(Icons.workspace_premium, color: Colors.amber, size: 32),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  cert.titleFa,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                Text(
                  cert.titleEn,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700, fontStyle: FontStyle.italic),
                  textAlign: TextAlign.center,
                ),
                const Divider(height: 24),
                Text(
                  'اعطا شده به: ${cert.studentNameFa} (${cert.studentNameEn})',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 6),
                Text(
                  'دوره: ${cert.courseFa}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
                  textAlign: TextAlign.center,
                ),
                Text(
                  cert.courseEn,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'رتبه: ${cert.gradeFa} • ${cert.gradeEn}',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green.shade900),
                  ),
                ),
                const Divider(height: 24),
                // QR Verification Area
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('تاریخ صدور: ${cert.issueDateJalali}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                        Text('Issue Date: ${cert.issueDateGregorian}', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('گواهینامه دوزبانه با کد QR استعلام معتبر دانلود شد')),
                        );
                      },
                      icon: const Icon(Icons.qr_code, size: 16),
                      label: const Text('استعلام آنلاین QR', style: TextStyle(fontSize: 11)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
