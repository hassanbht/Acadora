import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class ArtworkModel {
  final String id;
  final String title;
  final String studentName;
  final String medium;
  int likesCount;
  final bool isFeaturedOfMonth;
  bool isLikedByMe;

  ArtworkModel({
    required this.id,
    required this.title,
    required this.studentName,
    required this.medium,
    required this.likesCount,
    this.isFeaturedOfMonth = false,
    this.isLikedByMe = false,
  });
}

final artLikedArtworkIdsProvider =
    StateProvider.autoDispose<Set<String>>((ref) => {});

class ArtExhibitionGalleryScreen extends ConsumerStatefulWidget {
  final List<ArtworkModel>? sampleArtworks;
  final Function(String artworkId)? onLike;

  const ArtExhibitionGalleryScreen({
    super.key,
    this.sampleArtworks,
    this.onLike,
  });

  @override
  ConsumerState<ArtExhibitionGalleryScreen> createState() => _ArtExhibitionGalleryScreenState();
}

class _ArtExhibitionGalleryScreenState extends ConsumerState<ArtExhibitionGalleryScreen> {
  late List<ArtworkModel> _artworks;

  @override
  void initState() {
    super.initState();
    _artworks = widget.sampleArtworks ?? [
      ArtworkModel(
        id: 'art-1',
        title: 'گربه جادویی در جنگل شیشه‌ای',
        studentName: 'آرتین بهتویی',
        medium: 'فتوشاپ و قلم نوری Wacom',
        likesCount: 42,
        isFeaturedOfMonth: true,
      ),
      ArtworkModel(
        id: 'art-2',
        title: 'پرتره پاییزه روباه قرمز',
        studentName: 'رونیکا بهتویی',
        medium: 'گواش و مدادرنگی روی مقوا',
        likesCount: 28,
      ),
      ArtworkModel(
        id: 'art-3',
        title: 'شهر آینده و ربات‌های مهربان',
        studentName: 'کیان رضایی',
        medium: 'طراحی ایلوستریتور برداری',
        likesCount: 19,
      ),
    ];
  }

  void _toggleLike(ArtworkModel artwork) {
    final currentLikes = ref.read(artLikedArtworkIdsProvider);
    final isLiked = currentLikes.contains(artwork.id) || (artwork.isLikedByMe && !currentLikes.contains('unliked_${artwork.id}'));
    if (isLiked) {
      ref.read(artLikedArtworkIdsProvider.notifier).state = (Set<String>.from(currentLikes)..remove(artwork.id)..add('unliked_${artwork.id}'));
      artwork.likesCount--;
      artwork.isLikedByMe = false;
    } else {
      ref.read(artLikedArtworkIdsProvider.notifier).state = (Set<String>.from(currentLikes)..add(artwork.id)..remove('unliked_${artwork.id}'));
      artwork.likesCount++;
      artwork.isLikedByMe = true;
      widget.onLike?.call(artwork.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(artLikedArtworkIdsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('گالری و مسابقه آثار برتر ماه'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _artworks.length,
        itemBuilder: (context, index) {
          final art = _artworks[index];

          return Card(
            margin: const EdgeInsets.only(bottom: 16),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: art.isFeaturedOfMonth ? const BorderSide(color: AcadoraTheme.accent, width: 2) : BorderSide.none,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Artwork simulated banner
                Container(
                  height: 160,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: art.isFeaturedOfMonth
                          ? [const Color(0xFF1E293B), const Color(0xFF0F766E)]
                          : [Colors.grey[800]!, Colors.grey[700]!],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Stack(
                    children: [
                      Center(
                        child: Icon(
                          art.medium.contains('فتوشاپ') ? Icons.brush : Icons.palette,
                          size: 64,
                          color: Colors.white24,
                        ),
                      ),
                      if (art.isFeaturedOfMonth)
                        Positioned(
                          top: 12,
                          right: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AcadoraTheme.accent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.star, color: Colors.black, size: 14),
                                SizedBox(width: 4),
                                Text(
                                  'اثر برگزیده ماه 🏆',
                                  style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Artwork info
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              art.title,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                          ),
                          InkWell(
                            onTap: () => _toggleLike(art),
                            borderRadius: BorderRadius.circular(20),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              child: Row(
                                children: [
                                  Icon(
                                    art.isLikedByMe ? Icons.favorite : Icons.favorite_border,
                                    color: art.isLikedByMe ? AcadoraTheme.errorColor : Colors.grey,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    JalaliUtils.toPersianDigits(art.likesCount.toString()),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: art.isLikedByMe ? AcadoraTheme.errorColor : Colors.grey[800],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('خالق اثر: ${art.studentName}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                      Text('تکنیک: ${art.medium}', style: const TextStyle(color: Colors.grey, fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
