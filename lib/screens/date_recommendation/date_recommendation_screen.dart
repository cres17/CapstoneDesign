import 'package:flutter/material.dart';
import 'package:capstone_porj/services/api_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart' as xml;
import '../../constants/app_colors.dart';
import 'dart:convert'; // 한글 깨짐 방지용
import '../../config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DateRecommendationScreen extends StatefulWidget {
  const DateRecommendationScreen({Key? key}) : super(key: key);

  @override
  State<DateRecommendationScreen> createState() =>
      _DateRecommendationScreenState();
}

class _DateRecommendationScreenState extends State<DateRecommendationScreen> {
  // 위치기반 데이트 장소 데이터
  List<Map<String, dynamic>> _dateSpots = [];
  bool _isLoading = false;
  String? _errorMsg;
  bool _hasRequested = false; // 버튼 클릭 여부
  List<Map<String, dynamic>> _partners = [];
  bool _isPartnerLoading = false;

  // 3단계 상대방 목록 불러오기
  Future<void> _fetchDatePartners() async {
    setState(() {
      _isPartnerLoading = true;
      _errorMsg = null;
      _partners = [];
    });
    try {
      final int myUserId = await _getMyUserId();
      final url = '${AppConfig.serverUrl}/date-partners/$myUserId';
      final response = await http.get(
        Uri.parse(url),
        headers: await ApiAuth.headers(json: false),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        setState(() {
          _partners = List<Map<String, dynamic>>.from(data['partners']);
          _isPartnerLoading = false;
        });
      } else {
        setState(() {
          _errorMsg = '상대방 목록 불러오기 실패';
          _isPartnerLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMsg = '상대방 목록 오류: $e';
        _isPartnerLoading = false;
      });
    }
  }

  // 내 userId 가져오는 함수 (예시, 실제 구현에 맞게 수정)
  Future<int> _getMyUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('user_id') ?? -1;
  }

  // 중간값 위치로 데이트 장소 추천
  Future<void> _fetchDateSpotsAt(double lat, double lng) async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
      _dateSpots = [];
    });

    try {
      final url = Uri.parse(
        '${AppConfig.serverUrl}/api/date-spots',
      ).replace(queryParameters: {'lat': '$lat', 'lng': '$lng', 'rows': '30'});

      final response = await http.get(
        url,
        headers: await ApiAuth.headers(json: false),
      );
      if (response.statusCode == 200) {
        final document = xml.XmlDocument.parse(utf8.decode(response.bodyBytes));
        final items = document.findAllElements('item');
        final spots =
            items.map((item) {
              return {
                'title': item.getElement('title')?.text ?? '',
                'description': item.getElement('addr1')?.text ?? '',
                'location': item.getElement('addr1')?.text ?? '',
                'rating': 4.5,
                'tags': ['데이트', '맛집'],
                'imageUrl': item.getElement('firstimage')?.text ?? '',
              };
            }).toList();
        setState(() {
          _dateSpots = List<Map<String, dynamic>>.from(spots);
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMsg = '추천 장소 불러오기 실패';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMsg = '추천 장소 오류: $e';
        _isLoading = false;
      });
    }
  }

  // 1. 버튼 클릭 핸들러 (이 함수가 반드시 있어야 함)
  Future<void> _onRecommendButtonPressed() async {
    setState(() {
      _isPartnerLoading = true;
      _errorMsg = null;
      _hasRequested = false;
      _dateSpots = [];
    });

    // 1. 3단계 상대방 목록 불러오기
    await _fetchDatePartners();

    setState(() {
      _isPartnerLoading = false;
    });

    if (_partners.isEmpty) {
      setState(() {
        _errorMsg = '3단계까지 간 상대방이 없습니다.';
        _hasRequested = true;
      });
      return;
    }

    // 2. 상대방 선택 다이얼로그
    final selected = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) {
        return SimpleDialog(
          title: const Text('상대방 선택'),
          children:
              _partners.map((partner) {
                return SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, partner),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundImage:
                            partner['profile_image'] != null
                                ? NetworkImage(
                                  '${AppConfig.serverUrl}/user-profile/${partner['partner_id']}',
                                  headers: ApiAuth.imageHeaders(),
                                )
                                : null,
                        child:
                            partner['profile_image'] == null
                                ? const Icon(Icons.person)
                                : null,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${partner['nickname'] ?? '닉네임 없음'} (ID: ${partner['partner_id']})',
                      ),
                    ],
                  ),
                );
              }).toList(),
        );
      },
    );

    if (selected == null) {
      setState(() {
        _errorMsg = '상대방을 선택해주세요.';
        _hasRequested = true;
      });
      return;
    }


    // 3. 내 위치 받아오기
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() {
          _errorMsg = '위치 권한이 필요합니다.';
          _hasRequested = true;
        });
        return;
      }
    }
    if (permission == LocationPermission.deniedForever) {
      setState(() {
        _errorMsg = '위치 권한이 영구적으로 거부되었습니다. 설정에서 권한을 허용해주세요.';
        _hasRequested = true;
      });
      return;
    }

    Position myPosition = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    // 4. 중간값 계산
    double myLat = myPosition.latitude;
    double myLng = myPosition.longitude;
    double partnerLat =
        selected['latitude'] is String
            ? double.tryParse(selected['latitude']) ?? 0
            : (selected['latitude'] ?? 0);
    double partnerLng =
        selected['longitude'] is String
            ? double.tryParse(selected['longitude']) ?? 0
            : (selected['longitude'] ?? 0);


    double midLat = (myLat + partnerLat) / 2;
    double midLng = (myLng + partnerLng) / 2;


    // 5. 중간값 위치로 데이트 장소 추천
    await _fetchDateSpotsAt(midLat, midLng);

    setState(() {
      _hasRequested = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // "데이트장소 추천" 버튼
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _onRecommendButtonPressed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: const Text(
                  '데이트장소 추천',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 20),

            if (_isPartnerLoading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_hasRequested)
              Expanded(
                child:
                    _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : _errorMsg != null
                        ? Center(child: Text(_errorMsg!))
                        : _dateSpots.isEmpty
                        ? const Center(child: Text('추천 장소가 없습니다.'))
                        : ListView.builder(
                          itemCount: _dateSpots.length,
                          itemBuilder: (context, index) {
                            final spot = _dateSpots[index];
                            return DatePlaceCard(
                              title: spot['title'],
                              description: spot['description'],
                              location: spot['location'],
                              rating: spot['rating'],
                              tags: List<String>.from(spot['tags']),
                              imageUrl: spot['imageUrl'],
                            );
                          },
                        ),
              )
            else
              const Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.search, size: 80, color: AppColors.grey),
                      SizedBox(height: 16),
                      Text(
                        '버튼을 눌러 내 주변 데이트 장소를 추천받아보세요.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          color: AppColors.darkGrey,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class DatePlaceCard extends StatelessWidget {
  final String title;
  final String description;
  final String location;
  final double rating;
  final List<String> tags;
  final String imageUrl;

  const DatePlaceCard({
    Key? key,
    required this.title,
    required this.description,
    required this.location,
    required this.rating,
    required this.tags,
    required this.imageUrl,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 이미지 부분
          ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(15),
              topRight: Radius.circular(15),
            ),
            child: Stack(
              children: [
                Container(
                  width: double.infinity,
                  height: 150,
                  color: AppColors.lightGrey,
                  child: Center(
                    child: Icon(Icons.image, size: 50, color: Colors.grey[400]),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.star, color: Colors.amber, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          rating.toString(),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 내용 부분
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on,
                      color: AppColors.darkGrey,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      location,
                      style: const TextStyle(color: AppColors.darkGrey),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(description, style: const TextStyle(fontSize: 14)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                      tags.map((tag) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '#$tag',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                            ),
                          ),
                        );
                      }).toList(),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: () {
                      // 상세 페이지로 이동하거나 지도 앱 연동
                    },
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    child: const Text('위치 보기'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
