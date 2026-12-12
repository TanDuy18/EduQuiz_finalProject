import 'package:flutter/material.dart';
import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';

// 1. Model dữ liệu
class LecturerClassModel {
  final String id;
  final String title;
  final String subtitle;
  final int studentCount;
  final int openAssignments;
  final Color themeColor;

  const LecturerClassModel({ // Thêm const ở đây
    required this.id,
    required this.title,
    required this.subtitle,
    required this.studentCount,
    this.openAssignments = 0,
    required this.themeColor,
  });
}

class LecturerClassListPage extends StatelessWidget {
  const LecturerClassListPage({super.key}); // Thêm const ở đây

  // Data giả lập
  static const List<LecturerClassModel> _classes = [ // Thêm static const
    LecturerClassModel(
      id: '1',
      title: 'Lịch sử Đảng Cộng sản Việt Nam',
      subtitle: 'Nhóm 3.1 · HK I 2026-2027',
      studentCount: 38,
      openAssignments: 2,
      themeColor: Color(0xFF3B82F6),
    ),
    LecturerClassModel(
      id: '2',
      title: 'Chủ nghĩa xã hội khoa học',
      subtitle: 'Nhóm 2.2 · HK I 2026-2027',
      studentCount: 42,
      openAssignments: 1,
      themeColor: Color(0xFF0F766E),
    ),
    LecturerClassModel(
      id: '3',
      title: 'Tư tưởng Hồ Chí Minh',
      subtitle: 'Nhóm 1.4 · HK I 2026-2027',
      studentCount: 35,
      openAssignments: 0,
      themeColor: Color(0xFF8B5CF6),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kPageBg,
      // NÚT TẠO LỚP (FAB) - Thêm bóng đổ nổi bật
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {},
        backgroundColor: const Color(0xFF2563EB), // Xanh đậm hơn chút
        foregroundColor: Colors.white,
        elevation: 4, // Bóng đổ cho nút
        icon: const Icon(Icons.add_rounded, size: 24),
        label: Text(
          'Tạo lớp',
          style: AppTheme.heading(
            size: 16,
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),

      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Text(
                'Lớp của tôi',
                style: AppTheme.heading2(
                  size: 26,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF111827),
                ),
              ),
            ),

            // DANH SÁCH LỚP
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                itemCount: _classes.length,
                separatorBuilder: (context, index) => const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  return _ClassCard(
                    data: _classes[index],
                    onTap: () {},
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 2. Widget Thẻ hiển thị Lớp học
class _ClassCard extends StatelessWidget {
  const _ClassCard({required this.data, required this.onTap});

  final LecturerClassModel data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        // BÓNG ĐỔ SÂU HƠN ĐỂ NỔI BẬT
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1F2937).withOpacity(0.08), // Màu xám xanh đậm
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          splashColor: data.themeColor.withOpacity(0.1), // Hiệu ứng gợn sóng màu theo chủ đề lớp
          highlightColor: data.themeColor.withOpacity(0.05),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Dải màu Ribbon
                Container(
                  height: 6, 
                  width: double.infinity,
                  color: data.themeColor,
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Tên lớp
                      Text(
                        data.title,
                        style: AppTheme.heading(
                          size: 17,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF111827),
                          height: 1.3,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      // Phần subtitle (BẠN ĐÃ LỠ XÓA MẤT)
                      Text(
                        data.subtitle,
                        style: AppTheme.body(
                          size: 13,
                          color: const Color(0xFF6B7280),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Hàng chứa các Badge (BẠN CŨNG LỠ XÓA MẤT)
                      Row(
                        children: [
                          _buildBadge(
                            icon: Icons.people_alt_rounded,
                            text: '${data.studentCount} sinh viên',
                            bgColor: const Color(0xFFEFF6FF),
                            textColor: const Color(0xFF1D4ED8),
                          ),
                          if (data.openAssignments > 0) ...[
                            const SizedBox(width: 8),
                            _buildBadge(
                              text: '${data.openAssignments} bài đang mở',
                              bgColor: const Color(0xFFFFF7ED),
                              textColor: const Color(0xFFC2410C),
                            ),
                          ]
                        ],
                      )
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Hàm vẽ Badge (Làm màu sắc sắc nét hơn)
  Widget _buildBadge({
    IconData? icon,
    required String text,
    required Color bgColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: textColor.withOpacity(0.15), width: 1), // Thêm viền nhạt
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: AppTheme.body(size: 12, color: textColor).copyWith(
              fontWeight: FontWeight.w700, // Chữ đậm hơn
            ),
          ),
        ],
      ),
    );
  }
}
